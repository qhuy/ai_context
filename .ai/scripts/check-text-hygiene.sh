#!/bin/bash
# check-text-hygiene.sh — Fait échouer la CI et la suite locale sur deux familles
# de défauts dans les fichiers suivis par git (script source-only, mainteneur
# ai_context uniquement : le dépôt est public, un consommateur garde ses règles).
#
#   1. Caractères invisibles ou trompeurs : espaces de largeur nulle, marques de
#      direction bidirectionnelles, espaces insécables et espaces de largeur
#      inhabituelle, trait d'union conditionnel, séparateurs de ligne Unicode,
#      marque d'ordre des octets. Les emoji restent autorisés : le liant de
#      largeur nulle (U+200D), qui assemble les emoji composés, n'est pas visé.
#   2. Chemins personnels : /Users/<nom>/ et /home/<nom>/. Un repère comme
#      `<nom>`, `{user}`, `$USER` ou `...` n'est pas un nom et ne déclenche rien.
#
# Les fichiers .jinja du gabarit sont lus comme les autres ; les binaires, les
# liens symboliques et les fichiers suivis mais supprimés sont ignorés.
#
# Usage : bash .ai/scripts/check-text-hygiene.sh [--root=<dépôt>]
# Sortie : 0 aucun défaut ; 1 défaut(s), un par ligne « fichier:ligne: ... » ;
#          2 usage, dépôt illisible ou fichier suivi illisible (jamais un succès
#            sur un contrôle incomplet).
#
# Compatible bash 3.2 : la détection est faite par perl (présent sur macOS, les
# runners Linux et Git for Windows), sur les octets UTF-8, sans décodage : un
# fichier mal encodé ne masque pas les autres correspondances.

set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$script_dir/../.." && pwd)"

for arg in "$@"; do
  case "$arg" in
    --root=*) root="${arg#--root=}" ;;
    -h|--help) sed -n '2,24p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "❌ argument inconnu : $arg" >&2; exit 2 ;;
  esac
done

if ! git -C "$root" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "❌ check-text-hygiene : $root n'est pas un dépôt git" >&2
  exit 2
fi
if ! command -v perl >/dev/null 2>&1; then
  echo "❌ check-text-hygiene : perl introuvable" >&2
  exit 2
fi

perl - "$root" <<'PERL'
use strict;
use warnings;

my $root = shift @ARGV;
$| = 1;

# Exceptions explicites pour les exemples volontaires : préfixes exacts
# « /Users/<nom>/ » ou « /home/<nom>/ » tolérés. Liste vide au 2026-11-22 :
# le dépôt n'en contient aucun. Ajouter une entrée ici, avec sa raison.
my %allowed_paths = map { $_ => 1 } (
);

# Caractères visés, en octets UTF-8 (jamais de caractère littéral ici).
my $hidden = qr/
    \xC2[\xA0\xAD]          # U+00A0 espace insécable, U+00AD trait d'union conditionnel
  | \xD8\x9C                # U+061C marque de lettre arabe (direction)
  | \xE1\xA0\x8E            # U+180E séparateur de voyelles mongol
  | \xE2\x80[\x80-\x8C]     # U+2000-U+200A espaces de largeur variable, U+200B-U+200C largeur nulle
  | \xE2\x80[\x8E\x8F]      # U+200E-U+200F marques de direction
  | \xE2\x80[\xA8\xA9]      # U+2028-U+2029 séparateurs de ligne et de paragraphe
  | \xE2\x80[\xAA-\xAF]     # U+202A-U+202E enchâssements et forçages de direction, U+202F espace fine insécable
  | \xE2\x81[\x9F-\xA4]     # U+205F espace mathématique, U+2060-U+2064 largeur nulle
  | \xE2\x81[\xA6-\xA9]     # U+2066-U+2069 isolats de direction
  | \xE3\x80\x80            # U+3000 espace idéographique
  | \xEF\xBB\xBF            # U+FEFF espace insécable de largeur nulle (marque d'ordre des octets)
/x;

my $personal = qr{(?<![A-Za-z0-9_.~-])(/(?:Users|home)/[A-Za-z0-9][A-Za-z0-9._-]*/)};

sub family {
  my ($cp) = @_;
  return 'marque de direction bidirectionnelle'
    if $cp == 0x061C || $cp == 0x200E || $cp == 0x200F
    || ($cp >= 0x202A && $cp <= 0x202E) || ($cp >= 0x2066 && $cp <= 0x2069);
  return 'caractère de largeur nulle'
    if $cp == 0x200B || $cp == 0x200C || $cp == 0x180E || $cp == 0xFEFF
    || ($cp >= 0x2060 && $cp <= 0x2064) || $cp == 0x00AD;
  return 'séparateur de ligne Unicode' if $cp == 0x2028 || $cp == 0x2029;
  return 'espace insécable ou inhabituelle';
}

open(my $git, '-|', 'git', '-C', $root, 'ls-files', '-z')
  or die "check-text-hygiene : git ls-files impossible\n";
my @files = do { local $/ = "\0"; map { chomp; $_ } <$git> };
close($git) or die "check-text-hygiene : git ls-files a échoué\n";

my ($scanned, $defects, $unreadable) = (0, 0, 0);
for my $rel (@files) {
  my $path = "$root/$rel";
  next if -l $path || !-f $path;
  open(my $fh, '<:raw', $path) or do {
    print STDERR "$rel: fichier suivi illisible ($!)\n";
    $unreadable++;
    next;
  };
  my $content = do { local $/; <$fh> };
  close($fh);
  $content = '' unless defined $content;
  # Binaire selon la règle de git : un octet nul dans les 8000 premiers octets
  # (le test -B de perl prend pour du texte tout contenu UTF-8 valide).
  next if index(substr($content, 0, 8000), "\0") >= 0;
  $scanned++;
  my $n = 0;
  for my $line (split /(?<=\n)/, $content) {
    $n++;
    while ($line =~ /($hidden)/g) {
      my $bytes = $1;
      utf8::decode($bytes);
      my $cp = ord($bytes);
      printf "%s:%d: U+%04X %s\n", $rel, $n, $cp, family($cp);
      $defects++;
    }
    while ($line =~ /$personal/g) {
      next if $allowed_paths{$1};
      print "$rel:$n: chemin personnel $1\n";
      $defects++;
    }
  }
}

if ($unreadable) {
  print STDERR "✗ check-text-hygiene : $unreadable fichier(s) suivi(s) illisible(s), contrôle incomplet"
    . ($defects ? " ; $defects défaut(s) dans les fichiers lus" : '') . ".\n";
  exit 2;
}
if ($defects) {
  print STDERR "✗ check-text-hygiene : $defects défaut(s) dans $scanned fichier(s) suivi(s) lus. "
    . "Remplacer le caractère par sa notation (U+XXXX) ou une échappe, le chemin par un repère neutre.\n";
  exit 1;
}
print "✓ check-text-hygiene : $scanned fichier(s) suivi(s) lus, aucun caractère invisible ni chemin personnel\n";
exit 0;
PERL
