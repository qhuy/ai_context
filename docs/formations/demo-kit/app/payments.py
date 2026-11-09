"""Enregistrement des dépenses par utilisateur (pas de limite journalière pour l'instant)."""

_spent = {}


def reset():
    _spent.clear()


def record_spend(user_id, amount, day):
    """Enregistre une dépense positive pour un utilisateur à une date (texte AAAA-MM-JJ)."""
    if amount <= 0:
        raise ValueError("le montant doit être strictement positif")
    key = (user_id, day)
    _spent[key] = round(_spent.get(key, 0.0) + amount, 2)
    return _spent[key]


def spent_on(user_id, day):
    """Total dépensé par un utilisateur pour une date donnée."""
    return _spent.get((user_id, day), 0.0)
