namespace UsoIA.Core
{
    /// <summary>Inglés por defecto, español a elección. Cada texto lleva sus dos versiones juntas.</summary>
    public static class Idioma
    {
        public static bool Ingles = true;
        public static string T(string en, string es) { return Ingles ? en : es; }
    }
}
