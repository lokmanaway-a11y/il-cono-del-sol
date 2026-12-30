extends Resource

# Les objets partagent uniquement les surfaces. Transformations, collisions et
# état des véhicules restent propres à chaque instance.
@export var props: Array[Mesh] = []
@export var rail: Array[Mesh] = []
