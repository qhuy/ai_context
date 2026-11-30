using Api.Platform.Web;

namespace Api.Modules.Notes.Applications.Presentation;

/// <summary>Routes of the example module notes: list, create, read, change, delete, all for the role user.</summary>
public static class NotesEndpoints
{
    /// <summary>Registers the use cases and handlers of the module.</summary>
    public static void AddUseCases(IServiceCollection services)
    {
        services.AddScoped<UseCases.CreateNoteUseCaseHandler>();
        services.AddScoped<UseCases.GetNoteUseCaseHandler>();
        services.AddScoped<UseCases.ListNotesUseCaseHandler>();
        services.AddScoped<UseCases.UpdateNoteUseCaseHandler>();
        services.AddScoped<UseCases.DeleteNoteUseCaseHandler>();
        services.AddScoped<CreateNoteHandler>();
        services.AddScoped<GetNoteHandler>();
        services.AddScoped<ListNotesHandler>();
        services.AddScoped<UpdateNoteHandler>();
        services.AddScoped<DeleteNoteHandler>();
    }

    /// <summary>Declares the routes of the module.</summary>
    public static void Map(RouteTable routes)
    {
        ArgumentNullException.ThrowIfNull(routes);
        var user = Access.ForRole("user");
        routes.Add("GET", "/v1/notes", user, (HttpContext context, ListNotesHandler handler) => handler.HandleAsync(context), null, "limit", "cursor");
        routes.Add("POST", "/v1/notes", user, (HttpContext context, CreateNoteHandler handler) => handler.HandleAsync(context));
        routes.Add("GET", "/v1/notes/{id}", user, (HttpContext context, string id, GetNoteHandler handler) => handler.HandleAsync(context, id));
        routes.Add("PATCH", "/v1/notes/{id}", user, (HttpContext context, string id, UpdateNoteHandler handler) => handler.HandleAsync(context, id));
        routes.Add("DELETE", "/v1/notes/{id}", user, (HttpContext context, string id, DeleteNoteHandler handler) => handler.HandleAsync(context, id));
    }
}
