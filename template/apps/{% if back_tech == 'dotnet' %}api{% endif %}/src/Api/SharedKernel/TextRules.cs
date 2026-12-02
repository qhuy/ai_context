using System.Globalization;

namespace Api.SharedKernel;

/// <summary>Field rules shared by every module, written once (REU-1).</summary>
public static class TextRules
{
    /// <summary>Checks that <paramref name="value"/> (when given) counts between min and max characters (Unicode scalar values).</summary>
    public static IEnumerable<FieldError> Length(string field, string? value, int min, int max)
    {
        if (value is null)
        {
            yield break;
        }

        var n = value.EnumerateRunes().Count();
        if (n < min || n > max)
        {
            yield return new FieldError(field, min == 0
                ? string.Create(CultureInfo.InvariantCulture, $"at most {max} characters")
                : string.Create(CultureInfo.InvariantCulture, $"{min} to {max} characters"));
        }
    }
}
