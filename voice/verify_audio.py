"""Prépare les WAV de test à partir de deux modèles Piper locaux et de leurs fichiers JSON."""
import wave,numpy as np, pathlib as p, scipy.signal
from piper import PiperVoice
# « Iraï chîne » donne à Piper la prononciation française de Hiraishin.
words=['Effacement','Paralysie','Répulsion','Permutation','Retour','Gravité','Inversion','Ancrage','Silence','Ricochet','Duplication','Compression','Rupture spatiale','Sphère de l’espace infini','Boucle temporelle','Paume des mille mains','Iraï chîne','Barrage']
neg=['bonjour','tu me vois','salut tout le monde','tu m’entends','tu vas faire quoi','retourne à gauche','non','je reviens','regarde là haut','merci','pression','gravité retour','un retour','je te vois','attention','compression de données','il est où','pas maintenant','je vais utiliser gravité','tu es où','ferme la porte','attends je vais le pousser','effacement s’il te plaît','répression','la gravité','coucou','d’accord','retour retour','projection',
     'paume','mille mains','paume des deux mains','paume des mille mètres','pomme des mille pains','je lance paume des mille mains','paume des mille mains du temple',
     'Hiroshima','racine','la Chine','il ira en Chine','il ira chez nous','ira chiner','irai','Hiraishin maintenant',
     'ira en Chine','Irak et Chine','Iran et Chine',
     'barrage de coups','barrage de coupe','barrage en cours','barrage de coups de pied','je lance un barrage de coups']
for name in ['tom','siwis']:
 model=PiperVoice.load(name+'.onnx')
 path=p.Path('fixtures')/name
 path.mkdir(exist_ok=True,parents=True)
 ends=[]
 for i,word in enumerate(words+neg):
  chunks=list(model.synthesize(word+'.'))
  rate=chunks[0].sample_rate
  arr=np.frombuffer(b''.join(c.audio_int16_bytes for c in chunks),dtype='<i2').astype(float)
  arr=scipy.signal.resample_poly(arr,16000,rate)
  sig=np.where(abs(arr)>160)[0]
  arr=arr[max(0,sig[0]-160):sig[-1]+160]
  ends.append(str(2880+len(arr)))
  with wave.open(str(path/(str(i)+'.wav')),'wb') as w:
   w.setparams((1,2,16000,0,'NONE',''))
   w.writeframes(np.pad(arr,(2880,7680)).clip(-32767,32767).astype('<i2').tobytes())
 (path/'ends.txt').write_text('\n'.join(ends))
 print(name)
