"""Routes of the notes (role ``user``): read the input, call the service, write the answer.

No rule here: the service decides, the platform validates and answers errors.
"""

import uuid
from typing import Annotated, Final

from fastapi import APIRouter, Depends
from starlette.requests import Request
from starlette.responses import Response

from app.auth.dependencies import requires
from app.auth.identity import Identity
from app.notes.dependencies import OWNERS, OwnerDirectory, note_service
from app.notes.schemas import NoteCreate, NotePageRead, NoteRead, NoteUpdate
from app.notes.service import Note, NoteChange, NoteService
from app.platform.errors import NotFoundError
from app.platform.pagination import PageRequest
from app.platform.routing import add_route, page_request
from app.platform.validation import read_json

_USER: Final = requires("user")
_UUID_LENGTH: Final = 36

type Caller = Annotated[Identity, Depends(_USER)]
type Owners = Annotated[OwnerDirectory, Depends(OWNERS)]
type Service = Annotated[NoteService, Depends(note_service)]


def _read(note: Note) -> NoteRead:
    return NoteRead(
        id=note.id, title=note.title, body=note.body, created_at=note.created_at, updated_at=note.updated_at
    )


def _note_id(value: str) -> uuid.UUID:
    """The id of the path: anything but a canonical UUID is a note that does not exist."""
    try:
        if len(value) != _UUID_LENGTH:
            raise ValueError(value)
        return uuid.UUID(value)
    except ValueError:
        raise NotFoundError from None


async def list_notes(
    caller: Caller, owners: Owners, service: Service, page: Annotated[PageRequest, Depends(page_request)]
) -> NotePageRead:
    """One page of the notes of the caller, newest first."""
    result = await service.list(await owners.owner_id(caller.issuer, caller.subject), page)
    return NotePageRead(items=[_read(n) for n in result.items], next_cursor=result.next_cursor)


async def create_note(
    request: Request, caller: Caller, owners: Owners, service: Service, response: Response
) -> NoteRead:
    """Add a note of the caller."""
    data = await read_json(request, NoteCreate)
    note = await service.create(await owners.owner_id(caller.issuer, caller.subject), data.title, data.body)
    response.headers["Location"] = f"/v1/notes/{note.id}"
    return _read(note)


async def get_note(id: str, caller: Caller, owners: Owners, service: Service) -> NoteRead:
    """A note of the caller."""
    note_id = _note_id(id)
    return _read(await service.get(await owners.owner_id(caller.issuer, caller.subject), note_id))


async def update_note(id: str, request: Request, caller: Caller, owners: Owners, service: Service) -> NoteRead:
    """Change a note of the caller."""
    data = await read_json(request, NoteUpdate)
    note_id = _note_id(id)
    change = NoteChange(title=data.title, body=data.body)
    return _read(await service.update(await owners.owner_id(caller.issuer, caller.subject), note_id, change))


async def delete_note(id: str, caller: Caller, owners: Owners, service: Service) -> Response:
    """Remove a note of the caller."""
    note_id = _note_id(id)
    await service.delete(await owners.owner_id(caller.issuer, caller.subject), note_id)
    return Response(status_code=204)


def build_router() -> APIRouter:
    """The routes of the notes."""
    router = APIRouter()
    add_route(
        router, "GET", "/v1/notes", list_notes, access=_USER, query=("limit", "cursor"), response_model=NotePageRead
    )
    add_route(router, "POST", "/v1/notes", create_note, access=_USER, status_code=201, response_model=NoteRead)
    add_route(router, "GET", "/v1/notes/{id}", get_note, access=_USER, response_model=NoteRead)
    add_route(router, "PATCH", "/v1/notes/{id}", update_note, access=_USER, response_model=NoteRead)
    add_route(router, "DELETE", "/v1/notes/{id}", delete_note, access=_USER, status_code=204)
    return router
