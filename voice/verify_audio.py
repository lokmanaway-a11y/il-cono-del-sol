"""Prépare les WAV de test à partir de deux modèles Piper locaux et de leurs fichiers JSON."""
import argparse
import json
import wave
from pathlib import Path

import numpy as np
import onnxruntime
import scipy.signal
from piper import PiperVoice, SynthesisConfig
# « Iraï chîne » donne à Piper la prononciation française de Hiraishin.
words=['Effacement','Paralysie','Répulsion','Permutation','Retour','Gravité','Inversion','Ancrage','Silence','Ricochet','Duplication','Compression','Rupture spatiale','Sphère de l’espace infini','Boucle temporelle','Paume des mille mains','Iraï chîne','Barrage','Rika aide-moi','Répulsion céleste','Naissance de l’astre divin']
neg=['bonjour','tu me vois','salut tout le monde','tu m’entends','tu vas faire quoi','retourne à gauche','non','je reviens','regarde là haut','merci','pression','gravité retour','un retour','je te vois','attention','compression de données','il est où','pas maintenant','je vais utiliser gravité','tu es où','ferme la porte','attends je vais le pousser','effacement s’il te plaît','répression','la gravité','coucou','d’accord','retour retour','projection',
     'paume','mille mains','paume des deux mains','paume des mille mètres','pomme des mille pains','je lance paume des mille mains','paume des mille mains du temple',
     'Hiroshima','racine','la Chine','il ira en Chine','il ira chez nous','ira chiner','irai','Hiraishin maintenant',
     'ira en Chine','Irak et Chine','Iran et Chine',
     'barrage de coups','barrage de coupe','barrage en cours','barrage de coups de pied','je lance un barrage de coups']
rika_witnesses = [
    'Rika', 'Aide-moi', 'Rika à moi', 'Rika et moi', 'Rika est là', 'Rita aide-moi',
    'Rika aide-moi maintenant', 'S’il te plaît Rika aide-moi',
]

def speech(model, phrase, config=None):
    chunks = list(model.synthesize(phrase + '.', config))
    samples = np.frombuffer(b''.join(chunk.audio_int16_bytes for chunk in chunks), dtype='<i2').astype(float)
    samples = scipy.signal.resample_poly(samples, 16000, chunks[0].sample_rate)
    active = np.flatnonzero(abs(samples) > 160)
    return samples[max(0, active[0] - 160):active[-1] + 160]


def write_wave(file, samples):
    with wave.open(str(file), 'wb') as wav:
        wav.setparams((1, 2, 16000, 0, 'NONE', ''))
        wav.writeframes(np.pad(samples, (2880, 7680)).clip(-32767, 32767).astype('<i2').tobytes())


def generate_reference():
    for name in ('tom', 'siwis'):
        model = PiperVoice.load(name + '.onnx')
        directory = Path('fixtures') / name
        directory.mkdir(exist_ok=True, parents=True)
        ends = []
        for index, phrase in enumerate(words + neg):
            samples = speech(model, phrase)
            ends.append(str(2880 + len(samples)))
            write_wave(directory / f'{index}.wav', samples)
        (directory / 'ends.txt').write_text('\n'.join(ends))
        print(name)


def generate_alias_cases(all_commands=False):
    onnxruntime.set_seed(313)
    commands = [
        ('iraye-chine', 'Iraye chine', 16),
        ('irai-chine', 'Iraï chîne', 16),
        ('paume', 'Paume des mille mains', 15),
        ('teleportation', 'Téléportation', 16),
        ('frappe-divine', 'Frappe divine', 15),
        ('rika', 'Rika aide-moi', 18),
    ]
    witnesses = [
        'Il ira en Chine', 'J’irai en Chine', 'Irak et Chine', 'Iran et Chine',
        'Ira chiner', 'Irène chine', 'Il est riche', 'Il ira chez nous',
        'Paume des deux mains', 'Pomme des mille pains', 'Paume des mille mètres',
        'Paume des mille mains du temple', 'Pomme des mille mentons', 'Pomme des mille moments',
        'Il fait une frappe divine', 'Frappe divine maintenant', 'Frappe la vigne',
        'La téléportation fonctionne', 'Téléportation maintenant',
    ]
    witnesses += rika_witnesses
    corpus = Path('aliases')
    if all_commands:
        commands = [(f'sort-{index:02}', phrase, index) for index, phrase in enumerate(words)] + [
            command for command in commands if command[0] in ('teleportation', 'frappe-divine')
        ]
        commands += [('barrage-' + suffix, phrase, 17) for suffix, phrase in (
            ('par-age', 'Par âge'), ('parage', 'Parage'), ('rage', 'La rage'), ('age', 'À l’âge'))]
        witnesses = list(dict.fromkeys(neg + witnesses + [
            'Retouché', 'Arrache', 'rage', 'la rage de gagner', 'un barrage',
            'un classement par âge', 'à l’âge de vingt ans', 'les parages']))
        corpus = Path('stress')
    cases = []
    for name in ('tom', 'siwis'):
        model = PiperVoice.load(name + '.onnx')
        directory = corpus / name
        directory.mkdir(exist_ok=True, parents=True)
        for key, phrase, spell in commands:
            for label, pace in [('normal', 1.0), ('rapide', 0.82), ('lent', 1.18)]:
                samples = speech(model, phrase, SynthesisConfig(length_scale=pace))
                file = directory / f'{key}-{label}.wav'
                write_wave(file, samples)
                cases.append({'wav': file.relative_to(corpus).as_posix(), 'spell': spell})
                if label == 'normal':
                    file = directory / f'{key}-faible.wav'
                    write_wave(file, samples * 10 ** (-24 / 20))
                    cases.append({'wav': file.relative_to(corpus).as_posix(), 'spell': spell})
        for index, phrase in enumerate(witnesses):
            file = directory / f'temoin-{index:02}.wav'
            write_wave(file, speech(model, phrase))
            cases.append({'wav': file.relative_to(corpus).as_posix(), 'spell': -1})
        print(name)
    (corpus / 'cases.json').write_text(json.dumps(cases, indent=2), encoding='utf-8')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--aliases', action='store_true', help='génère le lot ciblé Hiraishin, Paume et Rika')
    mode.add_argument('--stress', action='store_true', help='teste tous les sorts à plusieurs débits et niveaux')
    args = parser.parse_args()
    if args.aliases or args.stress:
        generate_alias_cases(args.stress)
    else:
        generate_reference()
