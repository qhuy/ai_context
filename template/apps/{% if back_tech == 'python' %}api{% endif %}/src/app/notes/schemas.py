"""Schemas of the notes domain exposed by HTTP.

NoteCreate, NoteUpdate, Note and NotePage.
"""

import uuid
from datetime import datetime
from typing import Self

from pydantic import BaseModel, ConfigDict, Field, model_validator

from app.platform.validation import InputModel


class NoteCreate(InputModel):
    """Input of POST /v1/notes: unknown fields refused, bounds of the contract."""

    title: str = Field(min_length=1, max_length=200)
    body: str = Field(default="", max_length=10000)


class NoteUpdate(InputModel):
    """Input of PATCH /v1/notes/{id}: at least one field."""

    title: str | None = Field(default=None, min_length=1, max_length=200)
    body: str | None = Field(default=None, max_length=10000)

    @model_validator(mode="before")
    @classmethod
    def _no_null(cls, data: object) -> object:
        if isinstance(data, dict) and any(data.get(name, "") is None for name in ("title", "body")):
            msg = "title and body cannot be null"
            raise ValueError(msg)
        return data

    @model_validator(mode="after")
    def _at_least_one(self) -> Self:
        if self.title is None and self.body is None:
            msg = "at least one of title and body"
            raise ValueError(msg)
        return self


class NoteRead(BaseModel):
    """The Note schema of the contract, distinct from the domain type."""

    model_config = ConfigDict(extra="forbid")

    id: uuid.UUID
    title: str
    body: str
    created_at: datetime = Field(serialization_alias="createdAt")
    updated_at: datetime = Field(serialization_alias="updatedAt")


class NotePageRead(BaseModel):
    """The NotePage schema of the contract: ``nextCursor`` is null on the last page."""

    model_config = ConfigDict(extra="forbid")

    items: list[NoteRead]
    next_cursor: str | None = Field(serialization_alias="nextCursor")
