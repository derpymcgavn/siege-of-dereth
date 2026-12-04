using System.Text;

internal static class ChatText
{
    internal const string Invalid = "Use one line of up to 160 characters.";

    internal static string? Normalize(string? input)
    {
        var text = input?.Trim() ?? "";
        return text.Length == 0 || text.EnumerateRunes().Count() > 160 ||
            text.Any(c => char.IsControl(c) || c is '\u2028' or '\u2029' or (>= '\u202A' and <= '\u202E') or (>= '\u2066' and <= '\u2069'))
            ? null : text;
    }
}
