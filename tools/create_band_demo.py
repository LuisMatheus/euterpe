#!/usr/bin/env python3
"""Generate an original multi-part MusicXML example for Euterpe."""
from pathlib import Path
from xml.etree.ElementTree import Element, SubElement, ElementTree, indent

root=Element('score-partwise', version='4.0')
SubElement(root,'movement-title').text='Estudo de banda'
parts=SubElement(root,'part-list')
def field(parent,name,value):
    SubElement(parent,name).text=str(value)
def register(pid,name):
    p=SubElement(parts,'score-part',id=pid)
    field(p,'part-name',name)
for pid,name in [('lead','Guitarra solo'),('rhythm','Guitarra base'),('bass','Baixo'),('voice','Voz')]: register(pid,name)
for pid,count in [('lead',6),('rhythm',6),('bass',4),('voice',0)]:
    part=SubElement(root,'part',id=pid)
    for bar in range(1,13):
        measure=SubElement(part,'measure',number=str(bar))
        if bar==1:
            attrs=SubElement(measure,'attributes')
            field(attrs,'divisions',1)
            time=SubElement(attrs,'time');field(time,'beats',4);field(time,'beat-type',4)
            clef=SubElement(attrs,'clef');field(clef,'sign','TAB' if count else 'G');field(clef,'line',5 if count else 2)
            if count:
                details=SubElement(attrs,'staff-details');field(details,'staff-lines',count)
                tunings=[('E',2),('A',2),('D',3),('G',3),('B',3),('E',4)] if count==6 else [('E',1),('A',1),('D',2),('G',2)]
                for i,(step,octave) in enumerate(tunings,1):
                    t=SubElement(details,'staff-tuning',line=str(i));field(t,'tuning-step',step);field(t,'tuning-octave',octave)
        if bar in (1,7):
            direction=SubElement(measure,'direction'); dtype=SubElement(direction,'direction-type');metro=SubElement(dtype,'metronome')
            field(metro,'beat-unit','quarter');field(metro,'per-minute',96 if bar==1 else 112)
            SubElement(direction,'sound',tempo=str(96 if bar==1 else 112))
        if bar==3:
            left=SubElement(measure,'barline',location='left');SubElement(left,'repeat',direction='forward')
        for beat in range(4):
            note=SubElement(measure,'note')
            if count:
                string=1 if pid=='lead' else (count if pid=='bass' else 5)
                fret=(bar+beat)%5 if pid=='lead' else ((bar-1)//2)%3
                midi=({'lead':64,'rhythm':45,'bass':28}[pid])+fret
                names=[('C',0),('C',1),('D',0),('D',1),('E',0),('F',0),('F',1),('G',0),('G',1),('A',0),('A',1),('B',0)]
                step,alter=names[midi%12]
                pitch=SubElement(note,'pitch');field(pitch,'step',step)
                if alter: field(pitch,'alter',alter)
                field(pitch,'octave',midi//12-1)
                field(note,'duration',1);field(note,'type','quarter')
                tech=SubElement(SubElement(note,'notations'),'technical')
                field(tech,'string',string);field(tech,'fret',fret)
            else:
                pitch=SubElement(note,'pitch');field(pitch,'step',('E','G','A','G')[beat]);field(pitch,'octave',4)
                field(note,'duration',1);field(note,'type','quarter')
                lyr=SubElement(note,'lyric',number='1');field(lyr,'syllabic','single');field(lyr,'text',('Sol','vem','clare','ar')[beat])
        if bar==6:
            right=SubElement(measure,'barline',location='right');SubElement(right,'repeat',direction='backward',times='2')
indent(root,space='  ')
ElementTree(root).write(Path('Euterpe/Estudo de banda.musicxml'),encoding='utf-8',xml_declaration=True)
