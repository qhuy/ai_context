using System.Text.Json;
using Api.Platform.Errors;
using Microsoft.AspNetCore.Authorization;

namespace Api.Platform.Web;

/// <summary>
/// The access rule of a route: public, or an authenticated caller holding a
/// role. A route has exactly one; none is refused at registration, so no route
/// can be added without an explicit rule (deny by default, AUT-2).
/// </summary>
public sealed record Access
{
    private Access(bool isPublic, string role)
    {
        IsPublic = isPublic;
        Role = role;
    }

    /// <summary>Gets a value indicating whether anyone may call the route (health, sign-in).</summary>
    public bool IsPublic { get; }

    /// <summary>Gets the role a protected route requires.</summary>
    public string Role { get; }

    /// <summary>Gets the rule of a public route.</summary>
    public static Access Public { get; } = new(true, string.Empty);

    /// <summary>The rule of a route that requires an authenticated caller holding <paramref name="role"/>.</summary>
    public static Access ForRole(string role)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(role);
        return new(false, role);
    }

    /// <summary>Name of the authorization policy of a role.</summary>
    public static string PolicyOf(string role) => "role:" + role;
}

/// <summary>One operation of the contract.</summary>
/// <param name="Method">HTTP method.</param>
/// <param name="Pattern">Path in the syntax of the contract (/v1/notes/{id}).</param>
/// <param name="Access">Access rule.</param>
/// <param name="Query">Query parameters the route takes, each at most once; any other is refused with 400.</param>
/// <param name="Limiter">Rate limiter of the route, or null.</param>
/// <param name="Handler">Minimal API handler.</param>
public sealed record RouteSpec(string Method, string Pattern, Access Access, IReadOnlyList<string> Query, RateLimiter? Limiter, Delegate Handler);

/// <summary>
/// The routes of the API, declared by each module and mapped by Program.cs:
/// the route inventory (ROUTES_FILE), the match of path then method done
/// before authentication (404 and 405 in the single error format, with Allow),
/// the declared query parameters and the rate limits.
/// </summary>
public sealed class RouteTable
{
    private readonly List<RouteSpec> routes = [];

    /// <summary>Gets the declared routes.</summary>
    public IReadOnlyList<RouteSpec> Routes => routes;

    /// <summary>Declares a route. A route declared twice is a programming error, refused at start-up.</summary>
    public RouteTable Add(string method, string pattern, Access access, Delegate handler, RateLimiter? limiter = null, params string[] query)
    {
        ArgumentNullException.ThrowIfNull(access);
        ArgumentNullException.ThrowIfNull(handler);
        if (routes.Any(r => r.Method == method && r.Pattern == pattern))
        {
            throw new InvalidOperationException($"route {method} {pattern} declared twice");
        }

        routes.Add(new RouteSpec(method, pattern, access, query, limiter, handler));
        return this;
    }

    /// <summary>Gets the roles required by the protected routes.</summary>
    public IEnumerable<string> Roles => routes.Where(r => !r.Access.IsPublic).Select(r => r.Access.Role).Distinct(StringComparer.Ordinal);

    /// <summary>Maps every route on <paramref name="endpoints"/>: query check, rate limit, access rule, handler.</summary>
    public void MapAll(IEndpointRouteBuilder endpoints)
    {
        ArgumentNullException.ThrowIfNull(endpoints);
        foreach (var route in routes)
        {
            var allowed = route.Query;
            var builder = endpoints.MapMethods(route.Pattern, [route.Method], route.Handler)
                .AddEndpointFilter(async (context, next) => DeclaredQuery(context.HttpContext.Request, allowed) ? await next(context).ConfigureAwait(false) : Problems.Of(Problems.BadRequest));
            if (route.Limiter is { } limiter)
            {
                builder.AddEndpointFilter(async (context, next) => limiter.Allow(context.HttpContext, out var wait) ? await next(context).ConfigureAwait(false) : limiter.Refuse(context.HttpContext, wait));
            }

            if (route.Access.IsPublic)
            {
                builder.AllowAnonymous();
            }
            else
            {
                builder.RequireAuthorization(Access.PolicyOf(route.Access.Role));
            }

            builder.WithMetadata(route);
        }
    }

    /// <summary>Refuses, at start-up, an endpoint that declares no access rule.</summary>
    public static void CheckEveryEndpointHasARule(IEnumerable<Endpoint> endpoints)
    {
        ArgumentNullException.ThrowIfNull(endpoints);
        foreach (var endpoint in endpoints)
        {
            var hasRule = endpoint.Metadata.GetMetadata<IAllowAnonymous>() is not null || endpoint.Metadata.GetOrderedMetadata<IAuthorizeData>().Count > 0;
            if (!hasRule || endpoint.Metadata.GetMetadata<RouteSpec>() is null)
            {
                throw new InvalidOperationException($"endpoint {endpoint.DisplayName} has no access rule of the route table");
            }
        }
    }

    /// <summary>Matches a path, then a method.</summary>
    public RouteMatch Match(string method, string path)
    {
        var onPath = routes.Where(r => Matches(r.Pattern, path)).ToList();
        if (onPath.Count == 0)
        {
            return new RouteMatch(null, null);
        }

        var route = onPath.FirstOrDefault(r => r.Method == method);
        return new RouteMatch(route, route is null ? string.Join(", ", onPath.Select(r => r.Method).Order(StringComparer.Ordinal)) : null);
    }

    /// <summary>Writes the served routes to <paramref name="file"/>, one JSON line per route, for the conformance suite.</summary>
    public void WriteInventory(string file)
    {
        var lines = routes.OrderBy(r => r.Pattern, StringComparer.Ordinal).ThenBy(r => r.Method, StringComparer.Ordinal)
            .Select(r => JsonSerializer.Serialize(new Dictionary<string, string> { ["method"] = r.Method, ["path"] = r.Pattern }));
        File.WriteAllText(file, string.Concat(lines.Select(l => l + "\n")));
    }

    /// <summary>
    /// A path matches a pattern segment by segment, case included; {name}
    /// matches one non-empty segment; a trailing slash or an empty segment never matches.
    /// </summary>
    public static bool Matches(string pattern, string path)
    {
        ArgumentNullException.ThrowIfNull(pattern);
        ArgumentNullException.ThrowIfNull(path);
        if ((path != "/" && path.EndsWith('/')) || path.Contains("//", StringComparison.Ordinal))
        {
            return false;
        }

        var segments = pattern.Trim('/').Split('/');
        var parts = path.Trim('/').Split('/');
        if (segments.Length != parts.Length)
        {
            return false;
        }

        for (var i = 0; i < segments.Length; i++)
        {
            var isParameter = segments[i].StartsWith('{') && segments[i].EndsWith('}');
            if (isParameter ? parts[i].Length == 0 : !string.Equals(segments[i], parts[i], StringComparison.Ordinal))
            {
                return false;
            }
        }

        return true;
    }

    /// <summary>Accepts a query string whose parameters are all declared, each once.</summary>
    public static bool DeclaredQuery(HttpRequest request, IReadOnlyList<string> allowed)
    {
        ArgumentNullException.ThrowIfNull(request);
        ArgumentNullException.ThrowIfNull(allowed);
        foreach (var (name, values) in request.Query)
        {
            if (values.Count != 1 || !allowed.Contains(name, StringComparer.Ordinal))
            {
                return false;
            }
        }

        return true;
    }
}

/// <summary>Result of a match: the route, or the methods of a known path (405), or nothing (404).</summary>
/// <param name="Route">The route matched.</param>
/// <param name="Allow">Methods of the path when the method is not served.</param>
public sealed record RouteMatch(RouteSpec? Route, string? Allow);
