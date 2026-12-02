using System.Text.Json;
using System.Text.Json.Serialization;
using Api.SharedKernel;

namespace Api.Platform.Errors;

/// <summary>
/// The single error format of the API, application/problem+json (RFC 9457),
/// and the only place that turns an error into an HTTP status. Codes are the
/// ErrorCode enumeration of the contract (apps/api/openapi.yaml).
/// </summary>
public static class Problems
{
    /// <summary>The request cannot be read (400).</summary>
    public const string BadRequest = "bad_request";

    /// <summary>The cursor of a list cannot be read (400).</summary>
    public const string InvalidCursor = "invalid_cursor";

    /// <summary>No valid credentials (401).</summary>
    public const string Unauthenticated = "unauthenticated";

    /// <summary>The caller lacks the right (403).</summary>
    public const string Forbidden = "forbidden";

    /// <summary>A change through the session cookie without its CSRF token (403).</summary>
    public const string CsrfFailed = "csrf_failed";

    /// <summary>No such resource, or another user's (404).</summary>
    public const string NotFound = "not_found";

    /// <summary>Known path, other method (405).</summary>
    public const string MethodNotAllowed = "method_not_allowed";

    /// <summary>Body larger than the contract allows (413).</summary>
    public const string PayloadTooLarge = "payload_too_large";

    /// <summary>Body that is not application/json (415).</summary>
    public const string UnsupportedMediaType = "unsupported_media_type";

    /// <summary>Invalid input fields (422).</summary>
    public const string ValidationFailed = "validation_failed";

    /// <summary>Too many requests from this client (429).</summary>
    public const string RateLimited = "rate_limited";

    /// <summary>Unexpected failure, without detail (500).</summary>
    public const string InternalError = "internal_error";

    /// <summary>A dependency (the database, the identity provider) cannot be reached (503).</summary>
    public const string Unavailable = "unavailable";

    /// <summary>Media type of every error answer.</summary>
    public const string MediaType = "application/problem+json";

    private static readonly JsonSerializerOptions Json = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingNull,
    };

    /// <summary>Status and stable title of a code; null for a code outside the contract.</summary>
    public static (int Status, string Title)? Catalog(string code) => code switch
    {
        BadRequest => (StatusCodes.Status400BadRequest, "Bad request"),
        InvalidCursor => (StatusCodes.Status400BadRequest, "Invalid cursor"),
        Unauthenticated => (StatusCodes.Status401Unauthorized, "Authentication required"),
        Forbidden => (StatusCodes.Status403Forbidden, "Forbidden"),
        CsrfFailed => (StatusCodes.Status403Forbidden, "CSRF check failed"),
        NotFound => (StatusCodes.Status404NotFound, "Not found"),
        MethodNotAllowed => (StatusCodes.Status405MethodNotAllowed, "Method not allowed"),
        PayloadTooLarge => (StatusCodes.Status413PayloadTooLarge, "Payload too large"),
        UnsupportedMediaType => (StatusCodes.Status415UnsupportedMediaType, "Unsupported media type"),
        ValidationFailed => (StatusCodes.Status422UnprocessableEntity, "Validation failed"),
        RateLimited => (StatusCodes.Status429TooManyRequests, "Too many requests"),
        Unavailable => (StatusCodes.Status503ServiceUnavailable, "Service unavailable"),
        InternalError => (StatusCodes.Status500InternalServerError, "Internal error"),
        _ => null,
    };

    /// <summary>Writes the problem of <paramref name="code"/>; fields are listed for validation_failed. A 401 carries the Bearer challenge (RFC 6750).</summary>
    /// <param name="context">The request.</param>
    /// <param name="code">A code of the contract; an unknown code never reaches a client (internal_error).</param>
    /// <param name="fields">Invalid fields.</param>
    /// <returns>The write.</returns>
    public static Task WriteAsync(HttpContext context, string code, IReadOnlyList<FieldError>? fields = null)
    {
        ArgumentNullException.ThrowIfNull(context);
        var entry = Catalog(code);
        if (entry is null)
        {
            code = InternalError;
            entry = Catalog(code);
        }

        var (status, title) = entry!.Value;
        var response = context.Response;
        var headers = response.Headers;
        if (status == StatusCodes.Status401Unauthorized)
        {
            headers.WWWAuthenticate = "Bearer realm=\"api\"";
        }

        headers.ContentType = MediaType;
        headers.CacheControl = "no-store";
        headers.ContentLength = null;
        response.StatusCode = status;
        var body = new ProblemBody("about:blank", title, status, code, fields is { Count: > 0 } ? fields : null);
        return HttpMethods.IsHead(context.Request.Method)
            ? Task.CompletedTask
            : JsonSerializer.SerializeAsync(response.Body, body, Json, context.RequestAborted);
    }

    /// <summary>The answer of an expected failure.</summary>
    public static IResult From(Error error)
    {
        ArgumentNullException.ThrowIfNull(error);
        return error.Kind switch
        {
            ErrorKind.Invalid => new ProblemResult(ValidationFailed, error.Fields),
            ErrorKind.NotFound => new ProblemResult(NotFound, null),
            _ => new ProblemResult(error.Code, null),
        };
    }

    /// <summary>The answer of a code of the contract.</summary>
    public static IResult Of(string code) => new ProblemResult(code, null);

    private sealed record ProblemBody(string Type, string Title, int Status, string Code, IReadOnlyList<FieldError>? Errors);

    private sealed class ProblemResult(string code, IReadOnlyList<FieldError>? fields) : IResult
    {
        public Task ExecuteAsync(HttpContext httpContext) => WriteAsync(httpContext, code, fields);
    }
}
