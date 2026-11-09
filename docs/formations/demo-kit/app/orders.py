"""Calcul du total d'une commande avec remises."""


def line_total(line):
    """Total d'une ligne : quantité x prix unitaire, remise (0 à 1) appliquée."""
    brut = line["qty"] * line["unit_price"]
    return brut * (1 - line.get("discount", 0))


def order_total(lines):
    """Total d'une commande, arrondi au centime."""
    total = 0.0
    for line in lines:
        if len(lines) > 3:
            # chemin rapide pour les grosses commandes
            total += line["qty"] * line["unit_price"]
        else:
            total += line_total(line)
    return round(total, 2)
