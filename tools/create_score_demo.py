"""Create an original public-domain-style exercise for the notation reader."""
from pathlib import Path
from xml.etree import ElementTree as E


def add(parent, name, value=None, **attrs):
    node = E.SubElement(parent, name, attrs)
    if value is not None:
        node.text = str(value)
    return node


root = E.Element("score-partwise", version="4.0")
add(add(root, "work"), "work-title", "Estudo de claves")
part_list = add(root, "part-list")
add(add(part_list, "score-part", id="P1"), "part-name", "Guitarra")
part = add(root, "part", id="P1")
melodies = [
    [("E", 4, 0), ("G", 4, 0), ("B", 4, 0), ("E", 5, 0)],
    [("D", 5, 0), ("C", 5, 1), ("B", 4, 0), ("A", 4, 0)],
    [("E", 3, 0), ("G", 3, 0), ("B", 3, 0), ("D", 4, 0)],
    [("C", 4, 0), ("E", 4, 0), ("G", 4, 0), ("C", 5, 0)],
]
for number, notes in enumerate(melodies, 1):
    measure = add(part, "measure", number=str(number))
    if number in (1, 3, 4):
        attr = add(measure, "attributes")
        if number == 1:
            add(attr, "divisions", 2)
            key = add(attr, "key")
            add(key, "fifths", 1)
            time = add(attr, "time")
            add(time, "beats", 4)
            add(time, "beat-type", 4)
        clef = add(attr, "clef")
        sign, line = {1: ("G", 2), 3: ("F", 4), 4: ("C", 3)}[number]
        add(clef, "sign", sign)
        add(clef, "line", line)
    if number == 1:
        direction = add(measure, "direction", placement="above")
        metronome = add(add(direction, "direction-type"), "metronome")
        add(metronome, "beat-unit", "quarter")
        add(metronome, "per-minute", 92)
        harmony = add(measure, "harmony")
        add(add(harmony, "root"), "root-step", "E")
        add(harmony, "kind", "minor", text="m")
    if number == 2:
        direction = add(measure, "direction")
        add(add(direction, "direction-type"), "octave-shift", type="down", size="8", number="1")
    for step, octave, alter in notes:
        note = add(measure, "note")
        pitch = add(note, "pitch")
        add(pitch, "step", step)
        if alter:
            add(pitch, "alter", alter)
        add(pitch, "octave", octave)
        add(note, "duration", 2)
        add(note, "type", "quarter")
    if number == 2:
        direction = add(measure, "direction")
        add(add(direction, "direction-type"), "octave-shift", type="stop", size="8", number="1")
E.indent(root, space="  ")
E.ElementTree(root).write(Path(__file__).resolve().parent.parent / "KindleMusic" / "Estudo de claves.musicxml", encoding="utf-8", xml_declaration=True)
