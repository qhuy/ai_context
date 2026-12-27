"""Commandes de la caisse."""
import argparse
import datetime

from . import export, remises, ventes


def vendre(montant, code=None, client=None, paiement="carte", jour=None):
    net = remises.appliquer(montant, code, client)
    if paiement == "especes":
        net = ventes.arrondi_especes(net)
    toutes = ventes.lire()
    numero = max((v["numero"] for v in toutes), default=0) + 1
    toutes.append({"numero": numero, "montant": net, "paiement": paiement,
                   "jour": jour or datetime.date.today().isoformat()})
    ventes.ecrire(toutes)
    return numero


def total():
    return round(sum(v["montant"] for v in ventes.lire()), 2)


def ticket(numero):
    for v in ventes.lire():
        if v["numero"] == numero:
            return f"Vente n° {numero}\nTotale : {v['montant']:.2f} €\nPaiement : {v['paiement']}"
    raise ValueError(f"vente inconnue : {numero}")


def principal(args):
    analyse = argparse.ArgumentParser(prog="caisse")
    actions = analyse.add_subparsers(dest="action", required=True)
    p = actions.add_parser("vendre")
    p.add_argument("montant", type=float)
    p.add_argument("--code")
    p.add_argument("--client")
    p.add_argument("--paiement", choices=("carte", "especes"), default="carte")
    actions.add_parser("total")
    p = actions.add_parser("ticket")
    p.add_argument("numero", type=int)
    actions.add_parser("exporter")
    a = analyse.parse_args(args)
    try:
        if a.action == "vendre":
            print(vendre(a.montant, a.code, a.client, a.paiement))
        elif a.action == "total":
            print(f"{total():.2f}")
        elif a.action == "ticket":
            print(ticket(a.numero))
        else:
            print("\n".join(export.lignes()))
    except ValueError as erreur:
        print(erreur)
        return 1
    return 0
