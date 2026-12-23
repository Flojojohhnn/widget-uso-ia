/// Inglés por defecto, español a elección. Cada texto lleva sus dos versiones juntas.
public enum Idioma {
    public static var ingles = true
}

public func T(_ en: String, _ es: String) -> String { Idioma.ingles ? en : es }
