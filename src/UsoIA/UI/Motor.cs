using System;
using System.Diagnostics;
using System.IO;
using System.Net.NetworkInformation;
using System.Net.Sockets;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Threading;
using Microsoft.Win32;
using UsoIA.Core;
using static UsoIA.Core.Idioma;

namespace UsoIA.UI
{
    /// <summary>Decide cuándo consultar y guarda el estado que muestran la ventana, la barra y el ícono.</summary>
    sealed class Motor
    {
        public readonly Config Config;
        public Lectura Claude, Codex;
        public bool Leyendo { get; private set; }
        /// <summary>Hay una ventana de instalación o de ingreso abierta.</summary>
        public bool Esperando { get; private set; }
        public event Action Cambio;

        readonly FuenteClaude fClaude = new FuenteClaude();
        readonly FuenteCodex fCodex = new FuenteCodex();
        readonly DispatcherTimer reloj = new DispatcherTimer { Interval = TimeSpan.FromSeconds(15) };
        readonly Dispatcher hilo = Dispatcher.CurrentDispatcher;
        DateTimeOffset ultimoIntento = DateTimeOffset.MinValue;
        bool otraVez, yaProbeCodex;

        public Motor(Config c)
        {
            Config = c;
            Lectura a, b; Config.CargarUltimo(out a, out b);
            Claude = a; Codex = b;
            fClaude.TuvoSesion = c.TuvoClaude; fCodex.TuvoSesion = c.TuvoCodex;
            // Carpeta propia y vacía: así Claude Code no mira ningún proyecto.
            var dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "UsoIA", "trabajo");
            try { Directory.CreateDirectory(dir); fClaude.Carpeta = fCodex.Carpeta = dir; } catch (Exception) { }
            fClaude.HayInternet = () => Llega("api.anthropic.com");
            fCodex.HayInternet = () => Llega("chatgpt.com");
            reloj.Tick += (s, e) => Tic();
            SystemEvents.PowerModeChanged += (s, e) => { if (e.Mode == PowerModes.Resume) hilo.BeginInvoke(new Action(() => { ultimoIntento = DateTimeOffset.Now.AddMinutes(-Config.Intervalo).AddSeconds(20); })); };
            NetworkChange.NetworkAvailabilityChanged += (s, e) => { if (e.IsAvailable) hilo.BeginInvoke(new Action(() => { if (Claude.Estado == Estado.SinInternet || Codex.Estado == Estado.SinInternet) Refrescar(); })); };
        }

        public void Arrancar() { reloj.Start(); Refrescar(); }

        static bool Llega(string host)
        {
            if (!NetworkInterface.GetIsNetworkAvailable()) return false;
            if (!string.IsNullOrEmpty(Environment.GetEnvironmentVariable("HTTPS_PROXY"))) return true;
            try
            {
                using (var c = new TcpClient())
                    return c.ConnectAsync(host, 443).Wait(5000) && c.Connected;
            }
            catch (Exception) { return false; }
        }

        void Tic()
        {
            var ahora = DateTimeOffset.Now;
            var pasaron = ahora - ultimoIntento;
            bool sinRed = Claude.Estado == Estado.SinInternet;
            bool renovo = false;
            foreach (var l in new[] { Claude, Codex })
                foreach (var m in l.Medidores)
                    if (m.Renovado(ahora.AddSeconds(-20))) renovo = true;
            if (pasaron.TotalMinutes >= Config.Intervalo || (sinRed && pasaron.TotalSeconds >= 60) || (renovo && pasaron.TotalSeconds >= 180))
                Refrescar();
            else Avisar();
        }

        void Avisar() { var c = Cambio; if (c != null) c(); }

        /// <summary>Todo lo que está a la vista se vuelve a escribir en el momento.</summary>
        public void CambiarIdioma(bool ingles)
        {
            Config.Ingles = Idioma.Ingles = ingles;
            Config.Guardar(); Avisar();
        }

        /// <summary>Actualización a mano: no más de una cada 15 segundos.</summary>
        public void RefrescarAMano()
        {
            if ((DateTimeOffset.Now - ultimoIntento).TotalSeconds >= 15) Refrescar();
        }

        public async void Refrescar()
        {
            if (Leyendo) { otraVez = true; return; }
            Leyendo = true; ultimoIntento = DateTimeOffset.Now; Avisar();
            fClaude.RutaManual = Config.RutaClaude; fCodex.RutaManual = Config.RutaCodex;
            bool quiereGpt = Config.Gpt == true || (Config.Gpt == null && !yaProbeCodex); yaProbeCodex = true;
            Lectura a, b;
            try
            {
                var r = await Task.Run(() =>
                {
                    fClaude.PathExtra = fCodex.PathExtra = Config.PathRegistro();
                    return Tuple.Create(Probar(fClaude.Leer), quiereGpt ? Probar(fCodex.Leer) : Lectura.De(Estado.Cargando));
                });
                a = r.Item1; b = r.Item2;
            }
            finally { Leyendo = false; }

            if (a.Estado != Claude.Estado) Registro.Anotar("Claude: " + a.Estado);
            if (quiereGpt && b.Estado != Codex.Estado) Registro.Anotar("Codex: " + b.Estado);
            Claude = Lectura.Combinar(Claude, a);
            Codex = quiereGpt ? Lectura.Combinar(Codex, b) : b;
            // La primera vez, GPT aparece solo si Codex ya está instalado y con la sesión abierta.
            if (Config.Gpt == null && b.Estado == Estado.Ok) Config.Gpt = true;
            Config.TuvoClaude = fClaude.TuvoSesion; Config.TuvoCodex = fCodex.TuvoSesion;
            Config.Guardar(); Config.GuardarUltimo(Claude, Codex);
            Avisar();
            if (otraVez) { otraVez = false; Refrescar(); }
        }

        static Lectura Probar(Func<Lectura> f)
        {
            try { return f(); }
            catch (Exception e) { Registro.Anotar("Error al consultar: " + e.GetType().Name); return Lectura.De(Estado.Error); }
        }

        /// <summary>Instala o abre el ingreso oficial, según lo que falte. Todo pasa en la ventana del proveedor.</summary>
        public void Resolver(bool claude)
        {
            var l = claude ? Claude : Codex;
            if (l.Estado == Estado.NoInstalado) Instalar(claude); else Entrar(claude);
        }

        public void Entrar(bool claude)
        {
            var exe = claude ? fClaude.Ubicar() : fCodex.Ubicar();
            if (exe == null) { Instalar(claude); return; }
            var args = claude ? "auth login --claudeai" : "login";
            var psi = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "cmd.exe"),
                "/d /s /c \"title " + T("Sign in with your account", "Entrar con tu cuenta") + " & \"" + exe + "\" " + args + " || pause\"") { UseShellExecute = false };
            foreach (var k in new[] { "ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN", "OPENAI_API_KEY", "CLAUDECODE" })
                if (psi.EnvironmentVariables.ContainsKey(k)) psi.EnvironmentVariables.Remove(k);
            Abrir(psi);
        }

        void Instalar(bool claude)
        {
            var url = claude ? "https://claude.ai/install.ps1" : "https://chatgpt.com/codex/install.ps1";
            var t = claude
                ? T("Claude Code is Anthropic's official app, and it gives the widget its data.\n\nA window will open to download and install it from claude.ai.",
                    "Claude Code es el programa oficial de Anthropic que le da el dato al widget.\n\nSe va a abrir una ventana que lo descarga e instala desde claude.ai.")
                : T("Codex is OpenAI's official app, and it gives the widget its data.\n\nA window will open to download and install it from chatgpt.com.",
                    "Codex es el programa oficial de OpenAI que le da el dato al widget.\n\nSe va a abrir una ventana que lo descarga e instala desde chatgpt.com.");
            if (!Pregunta.Hacer(T("install", "instalar"), t, T("Install", "Instalar"), T("Not now", "Ahora no"))) return;
// El instalador oficial corre en su propio PowerShell; la pausa final deja leer qué pasó aunque falle.
            var ps = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
            var psi = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "cmd.exe"),
                "/d /s /c \"title " + T("Install ", "Instalar ") + (claude ? "Claude Code" : "Codex") + " & \"" + ps + "\" -NoProfile -ExecutionPolicy Bypass -Command \"irm " + url
                + " | iex\" & echo. & echo " + T("You can close this window now and go back to the widget.", "Ya podés cerrar esta ventana para volver al widget.") + " & pause >nul\"") { UseShellExecute = false };
            // Heredada de PowerShell 7, esta variable le esconde comandos básicos al PowerShell de Windows.
            if (psi.EnvironmentVariables.ContainsKey("PSModulePath")) psi.EnvironmentVariables.Remove("PSModulePath");
            Abrir(psi);
        }

        async void Abrir(ProcessStartInfo psi)
        {
            if (Esperando) return;
            Esperando = true; Avisar();
            try
            {
                using (var p = Process.Start(psi)) await Task.Run(() => p.WaitForExit());
            }
            catch (Exception e)
            {
                Registro.Anotar("No pude abrir la ventana: " + e.GetType().Name);
                Pregunta.Hacer(T("notice", "aviso"), T("I couldn't open the window. Please try again.", "No pude abrir la ventana. Probá de nuevo."), T("OK", "Entendido"), null);
            }
            Esperando = false;
            Refrescar();
        }
    }
}
