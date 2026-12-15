# TODO

## Simplification

Objectif : meilleure gestion de la cross-compilation

On supprime la cross compilation, mais on garde la possibilité de choisir le compilateur
(e.g. zig cc -target... pour fournir des binaires pour plusieurs plateformes).

On produit un unique binaire luax.
Le loader est simple et ne fait que simuler le she bang (i.e. marche aussi sous windows).
Ça suppose que LuaX doit d'abord être installé. (pb : dépendance à la version de luax, cela vaut-il le coup ?)

Pas sûr, ça allège la compilation mais pas l'utilisation.
