"""Schemas of the users domain exposed by HTTP (the User of the contract)."""

import uuid
from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field


class UserRead(BaseModel):
    """The User schema of the contract, distinct from the domain type."""

    model_config = ConfigDict(extra="forbid", populate_by_name=True)

    id: uuid.UUID
    issuer: str
    subject: str
    roles: list[str]
    created_at: datetime = Field(serialization_alias="createdAt")
