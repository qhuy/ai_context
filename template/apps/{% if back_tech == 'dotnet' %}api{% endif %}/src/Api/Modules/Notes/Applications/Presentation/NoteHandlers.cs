using Api.Auth;
using Api.Modules.Notes.Applications.UseCases;
using Api.Platform.Errors;
using Api.Platform.Paging;
using Api.Platform.Validation;
using Api.Platform.Web;

namespace Api.Modules.Notes.Applications.Presentation;

/// <summary>GET /v1/notes: one page of the notes of the caller.</summary>
internal sealed class ListNotesHandler(ListNotesUseCaseHandler useCase)
{
    /// <summary>Handles the request.</summary>
    public async Task<IResult> HandleAsync(HttpContext context)
    {
        var page = CursorPage.Parse(context.Request.Query);
        if (!page.IsSuccess)
        {
            return Problems.From(page.Error);
        }

        var caller = Identity.Of(context);
        var result = await useCase.HandleAsync(new ListNotesUseCaseQuery(caller.Issuer, caller.Subject, page.Value), context.RequestAborted).ConfigureAwait(false);
        return result.IsSuccess
            ? JsonResults.Ok(new NotePageResponse([.. result.Value.Page.Items.Select(NoteResponse.Of)], result.Value.Page.Next))
            : Problems.From(result.Error);
    }
}

/// <summary>POST /v1/notes: decode strictly, call the use case, encode; no rule here.</summary>
internal sealed class CreateNoteHandler(CreateNoteUseCaseHandler useCase)
{
    /// <summary>Handles the request.</summary>
    public async Task<IResult> HandleAsync(HttpContext context)
    {
        var input = await JsonInput.ReadAsync(context.Request, context.RequestAborted).ConfigureAwait(false);
        if (!input.IsSuccess)
        {
            return Problems.From(input.Error);
        }

        var request = new CreateNoteRequest(input.Value.Text("title"), input.Value.Text("body"));
        var read = input.Value.Close();
        if (!read.IsSuccess)
        {
            return Problems.From(read.Error);
        }

        var caller = Identity.Of(context);
        var result = await useCase.HandleAsync(new CreateNoteUseCaseCommand(caller.Issuer, caller.Subject, request.Title, request.Body), context.RequestAborted).ConfigureAwait(false);
        if (!result.IsSuccess)
        {
            return Problems.From(result.Error);
        }

        var note = NoteResponse.Of(result.Value.Note);
        return JsonResults.Created("/v1/notes/" + note.Id, note);
    }
}

/// <summary>GET /v1/notes/{id}.</summary>
internal sealed class GetNoteHandler(GetNoteUseCaseHandler useCase)
{
    /// <summary>Handles the request.</summary>
    public async Task<IResult> HandleAsync(HttpContext context, string id)
    {
        var caller = Identity.Of(context);
        var result = await useCase.HandleAsync(new GetNoteUseCaseQuery(caller.Issuer, caller.Subject, id), context.RequestAborted).ConfigureAwait(false);
        return result.IsSuccess ? JsonResults.Ok(NoteResponse.Of(result.Value.Note)) : Problems.From(result.Error);
    }
}

/// <summary>PATCH /v1/notes/{id}.</summary>
internal sealed class UpdateNoteHandler(UpdateNoteUseCaseHandler useCase)
{
    /// <summary>Handles the request.</summary>
    public async Task<IResult> HandleAsync(HttpContext context, string id)
    {
        var input = await JsonInput.ReadAsync(context.Request, context.RequestAborted).ConfigureAwait(false);
        if (!input.IsSuccess)
        {
            return Problems.From(input.Error);
        }

        var request = new UpdateNoteRequest(input.Value.Text("title"), input.Value.Text("body"));
        var read = input.Value.Close();
        if (!read.IsSuccess)
        {
            return Problems.From(read.Error);
        }

        var caller = Identity.Of(context);
        var result = await useCase.HandleAsync(new UpdateNoteUseCaseCommand(caller.Issuer, caller.Subject, id, request.Title, request.Body), context.RequestAborted).ConfigureAwait(false);
        return result.IsSuccess ? JsonResults.Ok(NoteResponse.Of(result.Value.Note)) : Problems.From(result.Error);
    }
}

/// <summary>DELETE /v1/notes/{id}.</summary>
internal sealed class DeleteNoteHandler(DeleteNoteUseCaseHandler useCase)
{
    /// <summary>Handles the request.</summary>
    public async Task<IResult> HandleAsync(HttpContext context, string id)
    {
        var caller = Identity.Of(context);
        var result = await useCase.HandleAsync(new DeleteNoteUseCaseCommand(caller.Issuer, caller.Subject, id), context.RequestAborted).ConfigureAwait(false);
        return result.IsSuccess ? JsonResults.NoContent() : Problems.From(result.Error);
    }
}
