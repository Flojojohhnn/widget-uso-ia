using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Text;
using System.Threading;
using System.Threading.Tasks;

namespace UsoIA.Core
{
    public sealed class Salida
    {
        public int Codigo;
        public string Texto = "";
        public string Errores = "";
        public bool Vencio;
    }

    public static class Procesos
    {
        public static bool EsWindows { get { return Path.DirectorySeparatorChar == '\\'; } }

        public static string Citar(string a)
        {
            if (a.Length > 0 && a.IndexOfAny(new[] { ' ', '\t', '"', '&', '(', ')', '^' }) < 0) return a;
            return "\"" + a.Replace("\"", "\\\"") + "\"";
        }

        /// <summary>Arma el arranque oculto del programa. Los .cmd de npm necesitan pasar por cmd.exe.</summary>
        public static ProcessStartInfo Preparar(string programa, string[] args, string carpeta)
        {
            var linea = string.Join(" ", args.Select(Citar));
            var psi = new ProcessStartInfo
            {
                UseShellExecute = false,
                CreateNoWindow = true,
                RedirectStandardInput = true,
                RedirectStandardOutput = true,
                RedirectStandardError = true,
                StandardOutputEncoding = new UTF8Encoding(false),
                StandardErrorEncoding = new UTF8Encoding(false)
            };
            if (!string.IsNullOrEmpty(carpeta)) psi.WorkingDirectory = carpeta;
            var ext = Path.GetExtension(programa).ToLowerInvariant();
            if (EsWindows && (ext == ".cmd" || ext == ".bat"))
            {
                psi.FileName = Path.Combine(Environment.SystemDirectory, "cmd.exe");
                psi.Arguments = "/d /s /c \"\"" + programa + "\" " + linea + "\"";
            }
            else { psi.FileName = programa; psi.Arguments = linea; }
            return psi;
        }

        public static Salida Correr(ProcessStartInfo psi, int msMax)
        {
            using (var p = new Process { StartInfo = psi })
            {
                p.Start();
                try { p.StandardInput.Close(); } catch (IOException) { }
                var o = p.StandardOutput.ReadToEndAsync();
                var e = p.StandardError.ReadToEndAsync();
                var r = new Salida();
                if (!p.WaitForExit(msMax)) { r.Vencio = true; Matar(p); }
                Task.WaitAll(new Task[] { o, e }, 3000);
                if (o.Status == TaskStatus.RanToCompletion) r.Texto = o.Result;
                if (e.Status == TaskStatus.RanToCompletion) r.Errores = e.Result;
                try { r.Codigo = r.Vencio ? -1 : p.ExitCode; } catch (InvalidOperationException) { r.Codigo = -1; }
                return r;
            }
        }

        /// <summary>Termina solo el proceso que abrió el widget, con sus hijos.</summary>
        public static void Matar(Process p)
        {
            try
            {
                if (p.HasExited) return;
                if (EsWindows)
                {
                    using (var k = Process.Start(new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "taskkill.exe"), "/T /F /PID " + p.Id)
                    { UseShellExecute = false, CreateNoWindow = true }))
                        k.WaitForExit(5000);
                }
                if (!p.HasExited) p.Kill();
            }
            catch (Exception) { }
        }

        /// <summary>Busca un programa en rutas conocidas y en el PATH (también el del registro, por si se instaló recién).</summary>
        public static string Buscar(IEnumerable<string> fijas, string[] nombres, string pathExtra)
        {
            foreach (var f in fijas)
                if (!string.IsNullOrEmpty(f) && File.Exists(f)) return f;
            var path = (Environment.GetEnvironmentVariable("PATH") ?? "") + Path.PathSeparator + (pathExtra ?? "");
            foreach (var dir in path.Split(Path.PathSeparator))
            {
                var d = Environment.ExpandEnvironmentVariables(dir.Trim().Trim('"'));
                if (d.Length == 0) continue;
                foreach (var n in nombres)
                {
                    try { var c = Path.Combine(d, n); if (Path.IsPathRooted(c) && File.Exists(c)) return c; }
                    catch (ArgumentException) { }
                }
            }
            return null;
        }
    }
}
