# Incantations de la 0.3.19

Avec le modèle tinyASR français local, deux voix synthétiques françaises (Tom et Siwis) ont été testées à trois débits. Chaque incantation est isolée. Les phrases témoins ne doivent déclencher aucun sort. Le relevé inclut les refus.

| Sort | Variantes essayées | Commandes réussies | Témoins refusés |
|---|---|---:|---:|
| Rasengan | Rasengan, Rasèngane | 12/12 | 14/14 |
| Tusk | Teusk, Teusque, Tusk | 17/18 | 24/24 |
| Barrage | Barrage, Parage, Par âge, La rage, À l’âge | 30/30 | 18/18 |

Seule la prise rapide de « Teusk » avec Tom est restée sans activation. La première série Tusk donnait 4 réussites sur 18. Les variantes phonétiques sont traitées sur le mot entier pour limiter les faux départs. Essaie « Teusk » en prononçant la fin du mot, ou « Rasèngane ».

Les séries Tusk et Rasengan ont été rejouées avec le paquet Linux exporté. La série Barrage est le contrôle de régression effectué depuis le projet. Les valeurs de décodage du [journal](voix.tsv) sont sensibles à la charge de la machine. Elles excluent la durée de la parole et ne représentent pas le délai complet du micro au geste. Aucun micro humain n’a été utilisé pour ce contrôle.
