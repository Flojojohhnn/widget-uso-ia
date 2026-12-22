using System;
using System.Collections.Generic;
using System.Globalization;
using System.Text;

namespace UsoIA.Core
{
    /// <summary>Lector y escritor JSON mínimo, para no depender de ninguna biblioteca externa.</summary>
    public static class Json
    {
        public static object Leer(string s)
        {
            var p = new Lector(s);
            var v = p.Valor(0);
            p.Espacios();
            if (!p.Fin) throw new FormatException("JSON con texto de más");
            return v;
        }

        public static bool Intentar(string s, out object v)
        {
            try { v = Leer(s); return true; }
            catch (Exception) { v = null; return false; }
        }

        public static Dictionary<string, object> Obj(object o) { return o as Dictionary<string, object>; }
        public static List<object> Lista(object o) { return o as List<object>; }

        /// <summary>Baja por una ruta de claves; devuelve null si algo falta.</summary>
        public static object En(object o, params string[] ruta)
        {
            foreach (var k in ruta)
            {
                var d = o as Dictionary<string, object>;
                if (d == null || !d.TryGetValue(k, out o)) return null;
            }
            return o;
        }

        public static string Texto(object o, params string[] ruta) { return En(o, ruta) as string; }
        public static double? Numero(object o, params string[] ruta)
        {
            var v = En(o, ruta);
            return v is double ? (double?)v : null;
        }
        public static bool? Logico(object o, params string[] ruta)
        {
            var v = En(o, ruta);
            return v is bool ? (bool?)v : null;
        }

        public static string Escribir(object o)
        {
            var sb = new StringBuilder();
            Escribir(sb, o);
            return sb.ToString();
        }

        static void Escribir(StringBuilder sb, object o)
        {
            if (o == null) sb.Append("null");
            else if (o is string) Cadena(sb, (string)o);
            else if (o is bool) sb.Append((bool)o ? "true" : "false");
            else if (o is IDictionary<string, object>)
            {
                sb.Append('{'); bool primero = true;
                foreach (var kv in (IDictionary<string, object>)o)
                {
                    if (!primero) sb.Append(','); primero = false;
                    Cadena(sb, kv.Key); sb.Append(':'); Escribir(sb, kv.Value);
                }
                sb.Append('}');
            }
            else if (o is IEnumerable<object>)
            {
                sb.Append('['); bool primero = true;
                foreach (var x in (IEnumerable<object>)o)
                {
                    if (!primero) sb.Append(','); primero = false;
                    Escribir(sb, x);
                }
                sb.Append(']');
            }
            else sb.Append(Convert.ToString(o, CultureInfo.InvariantCulture));
        }

        static void Cadena(StringBuilder sb, string s)
        {
            sb.Append('"');
            foreach (char c in s)
            {
                if (c == '"' || c == '\\') sb.Append('\\').Append(c);
                else if (c < 0x20) sb.Append("\\u").Append(((int)c).ToString("x4"));
                else sb.Append(c);
            }
            sb.Append('"');
        }

        sealed class Lector
        {
            readonly string s; int i;
            public Lector(string t) { s = t ?? ""; if (s.Length > 0 && s[0] == '\uFEFF') i = 1; }
            public bool Fin { get { return i >= s.Length; } }
            public void Espacios() { while (i < s.Length && (s[i] == ' ' || s[i] == '\t' || s[i] == '\r' || s[i] == '\n')) i++; }
            Exception Mal() { return new FormatException("JSON inválido en la posición " + i); }

            public object Valor(int prof)
            {
                if (prof > 200) throw Mal();
                Espacios();
                if (Fin) throw Mal();
                char c = s[i];
                if (c == '{')
                {
                    var d = new Dictionary<string, object>(); i++; Espacios();
                    if (!Fin && s[i] == '}') { i++; return d; }
                    while (true)
                    {
                        Espacios(); if (Fin || s[i] != '"') throw Mal();
                        var k = Cad(); Espacios();
                        if (Fin || s[i] != ':') throw Mal(); i++;
                        d[k] = Valor(prof + 1); Espacios();
                        if (Fin) throw Mal();
                        if (s[i] == ',') { i++; continue; }
                        if (s[i] == '}') { i++; return d; }
                        throw Mal();
                    }
                }
                if (c == '[')
                {
                    var l = new List<object>(); i++; Espacios();
                    if (!Fin && s[i] == ']') { i++; return l; }
                    while (true)
                    {
                        l.Add(Valor(prof + 1)); Espacios();
                        if (Fin) throw Mal();
                        if (s[i] == ',') { i++; continue; }
                        if (s[i] == ']') { i++; return l; }
                        throw Mal();
                    }
                }
                if (c == '"') return Cad();
                if (Sigue("true")) return true;
                if (Sigue("false")) return false;
                if (Sigue("null")) return null;
                int a = i;
                while (i < s.Length && "+-0123456789.eE".IndexOf(s[i]) >= 0) i++;
                double n;
                if (a == i || !double.TryParse(s.Substring(a, i - a), NumberStyles.Float, CultureInfo.InvariantCulture, out n)) throw Mal();
                return n;
            }

            bool Sigue(string p)
            {
                if (string.CompareOrdinal(s, i, p, 0, p.Length) != 0) return false;
                i += p.Length; return true;
            }

            string Cad()
            {
                i++; var sb = new StringBuilder();
                while (true)
                {
                    if (Fin) throw Mal();
                    char c = s[i++];
                    if (c == '"') return sb.ToString();
                    if (c != '\\') { sb.Append(c); continue; }
                    if (Fin) throw Mal();
                    c = s[i++];
                    switch (c)
                    {
                        case 'n': sb.Append('\n'); break;
                        case 't': sb.Append('\t'); break;
                        case 'r': sb.Append('\r'); break;
                        case 'b': sb.Append('\b'); break;
                        case 'f': sb.Append('\f'); break;
                        case 'u':
                            int u;
                            if (i + 4 > s.Length || !int.TryParse(s.Substring(i, 4), NumberStyles.HexNumber, CultureInfo.InvariantCulture, out u)) throw Mal();
                            sb.Append((char)u); i += 4; break;
                        case '"': case '\\': case '/': sb.Append(c); break;
                        default: throw Mal();
                    }
                }
            }
        }
    }
}
