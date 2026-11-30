using System.Buffers;
using System.Net.Http.Headers;
using System.Text.Json;
using System.Text.Unicode;
using Api.Platform.Errors;
using Api.SharedKernel;

namespace Api.Platform.Validation;

/// <summary>
/// Input validation at the boundary, the single one of the back: exactly one
/// JSON object of bounded size with media type application/json, read
/// strictly (unknown fields, null and wrong types refused), and the field
/// rules shared by every module.
/// </summary>
public sealed class JsonInput
{
    /// <summary>Largest accepted JSON body (contract: 64 KiB).</summary>
    public const int MaxBody = 64 * 1024;

    private static readonly JsonDocumentOptions Options = new()
    {
        MaxDepth = 64,
        CommentHandling = JsonCommentHandling.Disallow,
        AllowTrailingCommas = false,
    };

    private readonly Dictionary<string, JsonElement> fields;
    private readonly HashSet<string> known = new(StringComparer.Ordinal);
    private readonly List<FieldError> errors = [];

    private JsonInput(Dictionary<string, JsonElement> fields) => this.fields = fields;

    /// <summary>Reads the body of <paramref name="request"/> as one JSON object.</summary>
    /// <param name="request">The request.</param>
    /// <param name="cancellationToken">Cancels the read.</param>
    /// <returns>The object, or the error of the request (415, 413, 400, 422).</returns>
    public static async Task<Result<JsonInput>> ReadAsync(HttpRequest request, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(request);
        if (!MediaTypeHeaderValue.TryParse(request.ContentType, out var media)
            || !string.Equals(media.MediaType, "application/json", StringComparison.OrdinalIgnoreCase))
        {
            return Error.Malformed(Problems.UnsupportedMediaType);
        }

        var buffer = ArrayPool<byte>.Shared.Rent(MaxBody + 1);
        try
        {
            var length = 0;
            int read;
            while ((read = await request.Body.ReadAsync(buffer.AsMemory(length, MaxBody + 1 - length), cancellationToken).ConfigureAwait(false)) > 0)
            {
                length += read;
                if (length > MaxBody)
                {
                    return Error.Malformed(Problems.PayloadTooLarge);
                }
            }

            var raw = buffer.AsMemory(0, length);
            if (!Utf8.IsValid(raw.Span))
            {
                return Error.Malformed(Problems.BadRequest);
            }

            using var document = JsonDocument.Parse(raw, Options);
            var root = document.RootElement;
            if (root.ValueKind != JsonValueKind.Object)
            {
                return Error.Invalid([new FieldError(string.Empty, "a JSON object is expected")]);
            }

            var values = new Dictionary<string, JsonElement>(StringComparer.Ordinal);
            foreach (var property in root.EnumerateObject())
            {
                values[property.Name] = property.Value.Clone(); // the last one wins, like a JSON decoder into a map
            }

            return new JsonInput(values);
        }
        catch (Exception e) when (e is JsonException or InvalidOperationException) // InvalidOperation: a name that is not Unicode text
        {
            return Error.Malformed(Problems.BadRequest);
        }
        catch (BadHttpRequestException e) when (e.StatusCode == StatusCodes.Status413PayloadTooLarge)
        {
            return Error.Malformed(Problems.PayloadTooLarge);
        }
        finally
        {
            ArrayPool<byte>.Shared.Return(buffer);
        }
    }

    /// <summary>Reads an optional string field: null when absent; null or any other type is a field error.</summary>
    public string? Text(string name)
    {
        known.Add(name);
        if (!fields.TryGetValue(name, out var value))
        {
            return null;
        }

        if (value.ValueKind != JsonValueKind.String)
        {
            errors.Add(new FieldError(name, "must be a string"));
            return null;
        }

        try
        {
            var text = value.GetString();
            if (text is not null && text.Contains('\0', StringComparison.Ordinal))
            {
                errors.Add(new FieldError(name, "must not contain the NUL character")); // PostgreSQL cannot hold it
                return null;
            }

            return text;
        }
        catch (InvalidOperationException)
        {
            errors.Add(new FieldError(name, "must be a string"));
            return null;
        }
    }

    /// <summary>Gets how many known fields the object carries.</summary>
    public int Present => fields.Keys.Count(known.Contains);

    /// <summary>The field errors of the reads, unknown fields included.</summary>
    public Result<Unit> Close()
    {
        foreach (var name in fields.Keys.Where(name => !known.Contains(name)).Order(StringComparer.Ordinal))
        {
            errors.Add(new FieldError(name, "unknown field"));
        }

        return errors.Count > 0 ? Error.Invalid(errors) : default(Unit);
    }

}
