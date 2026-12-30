extends RefCounted
const NAMES = ["Effacement","Paralysie","Répulsion","Permutation","Retour","Gravité","Inversion","Ancrage","Silence","Ricochet","Duplication","Compression","Rupture spatiale","Sphère de l’espace infini","Boucle temporelle","Paume des mille mains","Hiraishin","Barrage","Rika aide-moi","Répulsion céleste","Naissance de l’astre divin","Tusk","Rasengan"]
const COLORS=["58eadc","ffdb54","ff6241","f78cf4","95d9ff","ef8657","a492ff","e6bc68","ff518f","77ffbd","81b5ff","c575ff","ff393e","b4d9ff","55edc6","ffcb48","ffd673","ff9c67","e2bbff","ffa259","ffd28d","66ddff","65baff"]
const DESC=[
"Attire ta cible à portée de poing et l’étourdit 0,8 s. Dans le vide, téléporte-toi en hauteur.",
"Étourdit 0,68 s. Les étourdissements successifs durent moins longtemps.",
"Projette tes adversaires. Un choc au mur les plaque 1 s. Vise le sol pour décoller.",
"Échange ta place avec un rival, une voiture ou une caisse. Saute dans le vide avant de viser.",
"Remonte ta trajectoire des 3 dernières secondes. Ta vie ne change pas.",
"Stoppe l’ascension. La cible prend les dégâts à l’impact puis reste clouée au sol.",
"Inverse la gravité d’une cible ou d’une caisse. Enchaîne avec Gravité.",
"Sans cible, protège-toi des projections. Vise un rival pour contrer son élan.",
"Interdis les sorts à une cible. Elle peut encore parler et frapper.",
"Renvoie les sorts ciblés. Guette la voix de ton adversaire.",
"Un double rejoue tes derniers pas. Change de direction pour le tromper.",
"Attire corps et caisses au point visé. Repousse ensuite le groupe.",
"Trois contractions écrasent la zone. Vise une issue étroite.",
"Aspire les cibles puis expulse-les au loin. Gare aux rebords.",
"Ramène les cibles dans la boucle à intervalles réguliers. Bloque leur fuite.",
"Un gardien doré surgit derrière toi et referme ses mains sur le point visé.","X lance le kunai. Dis « Hiraishin » pour rejoindre le dernier lancé, même en vol. Réserve de trois.","Ton double bloque la cible dès le premier coup. Garde-la en joue pour la projeter au treizième.",
"Pendant 6 s, Rika te suit et griffe l’ennemi visible le plus proche à moins de 5 m. Six rafales de 3 coups.",
"Repousse à 360° en 0,5 s. Les ennemis projetés contre un mur y restent plaqués 1 s.",
"Enferme ta cible dans un astre de roche. Après 2,4 s, il explose dans un rayon de 10 m.",
"Arme cinq ongles en rotation pendant 8 s. Un clic gauche par tir. Le poing revient après le dernier.",
"Ton prochain direct projette la cible et peut la plaquer au mur. Seul le contact inflige des dégâts. Un coup raté consomme la sphère."]

# Dégâts directs. Les chutes et les impacts sont comptés séparément.
const DAMAGE=["0 PV  ·  ATTRACTION","6 PV  ·  ÉTOURDIT","8–16 PV  +  IMPACT","0 PV  ·  ÉCHANGE","0 PV  ·  REPLI","24–50 PV · PLAQUE","0 PV  +  CHUTE","0 PV  ·  DÉFENSE","0 PV  ·  ENTRAVE","0 PV  ·  RENVOI","0 PV  ·  LEURRE","8 PV  +  IMPACT","11 + 14 + 24 PV","36 PV  +  IMPACT","3 × 10 PV","46 PV · ÉTOURDIT","0 PV  ·  KUNAI","12 × 3 + 12 PV","18 × 5 PV","15 PV  +  IMPACT","15–70 PV","5 × 11 PV","72 PV  ·  CONTACT"]
const MODE=["Rayon instantané","Rayon instantané","Cône instantané","Rayon instantané","Sur soi","Projectile","Projectile","Rayon ou soi","Projectile","Sur soi","Sur soi","Zone instantanée","Zone en 3 temps","Zone d’attraction","Zone en 3 temps","Zone de frappe","Lancer en ligne droite","Rafale au corps à corps","Invocation  ·  6 s","Onde à 360°","Élévation puis explosion","Tir manuel","Corps à corps  ·  5 s"]
const STATUS=["Attraction","Immobilisation","Onde de choc","Échange","Temps inversé","Écrasement","Gravité inversée","Ancrage actif","Sorts bloqués","Renvoi","Double créé","Attraction","Rupture","Aspiration","Boucle active","Mille mains","Téléportation","Rafale","Invocation","Onde à 360°","Astre divin","Cinq tirs","Direct armé"]
