#!/usr/bin/env python3
"""Create an original MusicXML example with chord shapes."""
from pathlib import Path
from xml.etree.ElementTree import Element, SubElement, ElementTree, indent
root=Element('score-partwise',version='4.0')
SubElement(root,'movement-title').text='Estudo de acordes'
partlist=SubElement(root,'part-list')
entry=SubElement(partlist,'score-part',id='guitar')
SubElement(entry,'part-name').text='Guitarra'
part=SubElement(root,'part',id='guitar')
def field(node,key,value): SubElement(node,key).text=str(value)
open_strings={1:64,2:59,3:55,4:50,5:45,6:40}
spelling=[('C',0),('C',1),('D',0),('D',1),('E',0),('F',0),('F',1),('G',0),('G',1),('A',0),('A',1),('B',0)]
# E5, F5, E minor and an intentionally ambiguous C-sus2 / G-sus4.
shapes=[[(6,0),(5,2)],[(6,1),(5,3)],[(6,0),(5,2),(4,2),(3,0),(2,0),(1,0)],[(5,3),(4,0),(3,0)]]
for i,shape in enumerate(shapes,1):
 m=SubElement(part,'measure',number=str(i))
 if i==1:
  a=SubElement(m,'attributes');field(a,'divisions',1)
  t=SubElement(a,'time');field(t,'beats',4);field(t,'beat-type',4)
  c=SubElement(a,'clef');field(c,'sign','TAB');field(c,'line',5)
  d=SubElement(a,'staff-details');field(d,'staff-lines',6)
  for line,(step,octave) in enumerate([('E',2),('A',2),('D',3),('G',3),('B',3),('E',4)],1):
   tune=SubElement(d,'staff-tuning',line=str(line));field(tune,'tuning-step',step);field(tune,'tuning-octave',octave)
 if i==2:
  harmony=SubElement(m,'harmony');r=SubElement(harmony,'root');field(r,'root-step','F');field(harmony,'kind','power')
  frame=SubElement(harmony,'frame');field(frame,'frame-strings',6);field(frame,'frame-frets',4)
  for string,fret in shape:
   fn=SubElement(frame,'frame-note');field(fn,'string',string);field(fn,'fret',fret)
 for index,(string,fret) in enumerate(shape):
  note=SubElement(m,'note')
  if index: SubElement(note,'chord')
  midi=open_strings[string]+fret;step,alter=spelling[midi%12]
  pitch=SubElement(note,'pitch');field(pitch,'step',step)
  if alter: field(pitch,'alter',alter)
  field(pitch,'octave',midi//12-1);field(note,'duration',4);field(note,'type','whole')
  technical=SubElement(SubElement(note,'notations'),'technical');field(technical,'string',string);field(technical,'fret',fret)
indent(root,space='  ')
ElementTree(root).write(Path('Euterpe/Estudo de acordes.musicxml'),encoding='utf-8',xml_declaration=True)
