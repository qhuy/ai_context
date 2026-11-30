using System.Text.Json;

namespace Api.Platform.Web;

/// <summary>JSON answers of the API: media type application/json, camelCase properties.</summary>
public static class JsonResults
{
    /// <summary>Serializer settings of every JSON answer.</summary>
    public static JsonSerializerOptions Options { get; } = new() { PropertyNamingPolicy = JsonNamingPolicy.CamelCase };

    /// <summary>200 with <paramref name="value"/>.</summary>
    public static IResult Ok<T>(T value) => new JsonResult<T>(StatusCodes.Status200OK, value, null);

    /// <summary>201 with <paramref name="value"/> and its Location.</summary>
    public static IResult Created<T>(string location, T value) => new JsonResult<T>(StatusCodes.Status201Created, value, location);

    /// <summary>204, no body.</summary>
    public static IResult NoContent() => Results.StatusCode(StatusCodes.Status204NoContent);

    private sealed class JsonResult<T>(int status, T value, string? location) : IResult
    {
        public Task ExecuteAsync(HttpContext httpContext)
        {
            var response = httpContext.Response;
            response.StatusCode = status;
            response.ContentType = "application/json";
            if (location is not null)
            {
                response.Headers.Location = location;
            }

            return JsonSerializer.SerializeAsync(response.Body, value, Options, httpContext.RequestAborted);
        }
    }
}
