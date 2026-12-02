using System.Buffers.Text;
using System.Globalization;
using System.Text;
using System.Text.Json;
using Api.Platform.Errors;
using Api.SharedKernel;

namespace Api.Platform.Paging;

/// <summary>The position after which the next page starts: creation time, then id.</summary>
/// <param name="CreatedAt">Creation time of the last item seen.</param>
/// <param name="Id">Id of the last item seen.</param>
public sealed record Cursor(DateTime CreatedAt, Guid Id);

/// <summary>A validated page request: <paramref name="Limit"/> items after <paramref name="After"/> (null: first page).</summary>
/// <param name="Limit">Items of the page.</param>
/// <param name="After">Cursor of the previous page.</param>
public sealed record PageRequest(int Limit, Cursor? After);

/// <summary>One page and the cursor of the next one (null on the last page).</summary>
/// <param name="Items">Items of the page.</param>
/// <param name="Next">Opaque cursor of the next page.</param>
/// <typeparam name="T">Type of the items.</typeparam>
public sealed record Page<T>(IReadOnlyList<T> Items, string? Next);

/// <summary>
/// The single cursor pagination of the API: lists are sorted by creation time
/// then id, both descending, and walked with an opaque cursor that carries the
/// last item seen (keyset pagination, no OFFSET).
/// </summary>
public static class CursorPage
{
    /// <summary>Default size of a page (contract: components.parameters.Limit).</summary>
    public const int DefaultLimit = 20;

    /// <summary>Largest page.</summary>
    public const int MaxLimit = 100;

    private const int MaxCursor = 512;
    private const string TimeFormat = "yyyy-MM-dd'T'HH:mm:ss.FFFFFFF'Z'";

    /// <summary>
    /// Reads the limit and cursor query parameters: another parameter, or one of
    /// them given twice, is bad_request; a limit outside 1 to 100 is a field
    /// error; an unreadable cursor is invalid_cursor.
    /// </summary>
    public static Result<PageRequest> Parse(IQueryCollection query)
    {
        ArgumentNullException.ThrowIfNull(query);
        foreach (var (name, values) in query)
        {
            if (name is not ("limit" or "cursor") || values.Count != 1)
            {
                return Error.Malformed(Problems.BadRequest);
            }
        }

        var limit = DefaultLimit;
        if (query.TryGetValue("limit", out var rawLimit))
        {
            if (!int.TryParse(rawLimit.ToString(), NumberStyles.AllowLeadingSign, CultureInfo.InvariantCulture, out limit) || limit is < 1 or > MaxLimit)
            {
                return Error.Invalid([new FieldError("limit", "must be an integer between 1 and 100")]);
            }
        }

        Cursor? after = null;
        if (query.TryGetValue("cursor", out var rawCursor))
        {
            after = Decode(rawCursor.ToString());
            if (after is null)
            {
                return Error.Malformed(Problems.InvalidCursor);
            }
        }

        return new PageRequest(limit, after);
    }

    /// <summary>The opaque form of <paramref name="cursor"/>.</summary>
    public static string Encode(Cursor cursor)
    {
        ArgumentNullException.ThrowIfNull(cursor);
        var wire = new Wire(cursor.CreatedAt.ToUniversalTime().ToString(TimeFormat, CultureInfo.InvariantCulture), cursor.Id.ToString("D"));
        return Base64Url.EncodeToString(JsonSerializer.SerializeToUtf8Bytes(wire));
    }

    /// <summary>
    /// Cuts a result read with Limit + 1 rows: the page, and the cursor of the
    /// next one (null on the last page).
    /// </summary>
    public static Page<T> Next<T>(IReadOnlyList<T> rows, int limit, Func<T, Cursor> key)
    {
        ArgumentNullException.ThrowIfNull(rows);
        ArgumentNullException.ThrowIfNull(key);
        if (rows.Count <= limit)
        {
            return new Page<T>(rows, null);
        }

        var items = rows.Take(limit).ToList();
        return new Page<T>(items, Encode(key(items[^1])));
    }

    private static Cursor? Decode(string value)
    {
        if (value.Length == 0 || value.Length > MaxCursor || !Base64Url.IsValid(value))
        {
            return null;
        }

        try
        {
            var wire = JsonSerializer.Deserialize<Wire>(Base64Url.DecodeFromChars(value));
            if (wire?.T is null || wire.Id is null
                || !DateTime.TryParseExact(wire.T, TimeFormat, CultureInfo.InvariantCulture, DateTimeStyles.AdjustToUniversal | DateTimeStyles.AssumeUniversal, out var at)
                || wire.Id.Length != 36 || !Guid.TryParseExact(wire.Id, "D", out var id))
            {
                return null;
            }

            return new Cursor(DateTime.SpecifyKind(at, DateTimeKind.Utc), id);
        }
        catch (JsonException)
        {
            return null;
        }
        catch (FormatException)
        {
            return null;
        }
    }

    private sealed record Wire(string? T, string? Id)
    {
        [System.Text.Json.Serialization.JsonPropertyName("t")]
        public string? T { get; init; } = T;

        [System.Text.Json.Serialization.JsonPropertyName("id")]
        public string? Id { get; init; } = Id;
    }

    /// <summary>UTF-8 text of an opaque cursor, for tests.</summary>
    internal static string Inspect(string value) => Encoding.UTF8.GetString(Base64Url.DecodeFromChars(value));
}
