using System;
using System.Linq;
using System.Threading;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Media;

namespace UsoIA.UI
{
    static class Programa
    {
        const string Id = @"Local\UsoIA-7c1f";

        [STAThread]
        static int Main(string[] args)
        {
            bool primero;
            using (var unico = new Mutex(true, Id, out primero))
            using (var avisoMostrar = new EventWaitHandle(false, EventResetMode.AutoReset, Id + "-mostrar"))
            using (var avisoCerrar = new EventWaitHandle(false, EventResetMode.AutoReset, Id + "-cerrar"))
            {
                bool cerrar = args.Contains("--cerrar"), abrirAjustes = args.Contains("--ajustes");
                if (!primero)
                {
                    if (cerrar)
                    {
                        avisoCerrar.Set();
                        try { if (unico.WaitOne(8000)) unico.ReleaseMutex(); } catch (AbandonedMutexException) { }
                    }
                    else avisoMostrar.Set();
                    return 0;
                }
                if (cerrar) return 0;

                // Ventana chica: dibujar por software gasta menos memoria que abrir la placa de video.
                RenderOptions.ProcessRenderMode = RenderMode.SoftwareOnly;
                var app = new Application { ShutdownMode = ShutdownMode.OnExplicitShutdown };
                app.DispatcherUnhandledException += (s, e) => { Registro.Anotar("Error: " + e.Exception.GetType().Name + " en " + (e.Exception.TargetSite == null ? "?" : e.Exception.TargetSite.Name)); e.Handled = true; };

                var config = Config.Cargar(); Core.Idioma.Ingles = config.Ingles;
                var motor = new Motor(config);
                Ventana ventana = null; Ajustes ajustes = null; Bandeja bandeja = null;
                Action abrir = () =>
                {
                    if (ajustes == null) { ajustes = new Ajustes(motor, ventana.Aplicar, ventana.AlRincon); ajustes.Closed += (s, e) => ajustes = null; ajustes.Show(); }
                    if (ajustes.WindowState == WindowState.Minimized) ajustes.WindowState = WindowState.Normal;
                    ajustes.Activate();
                };
                ventana = new Ventana(motor, abrir, () => bandeja.AbrirMenu());
                bandeja = new Bandeja(motor, () => ventana.Querida, ventana.Mostrar, abrir, ventana.Aplicar, () => app.Shutdown());
                app.Exit += (s, e) => bandeja.Dispose();
                app.SessionEnding += (s, e) => app.Shutdown();

                ThreadPool.RegisterWaitForSingleObject(avisoMostrar, (o, t) => app.Dispatcher.BeginInvoke(new Action(() => ventana.Mostrar(true))), null, -1, false);
                ThreadPool.RegisterWaitForSingleObject(avisoCerrar, (o, t) => app.Dispatcher.BeginInvoke(new Action(() => app.Shutdown())), null, -1, false);

                ventana.Mostrar(true); motor.Arrancar();
                if (abrirAjustes) abrir();
                if (!config.Presentado) { config.Presentado = true; config.Guardar(); }
                app.Run();
                unico.ReleaseMutex();
                return 0;
            }
        }
    }
}
