extends Resource
# Banque immuable générée hors partie. Chaque invocation conserve son propre
# matériau et son propre squelette, jamais d'uniformes d'animation partagés.
@export var meshes:Array[Mesh]=[]
@export var voices:Array[AudioStreamWAV]=[]
