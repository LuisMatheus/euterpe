#!/bin/sh
# Supply the W3C MusicXML 4.0 XSD with its xml.xsd and xlink.xsd imports available locally.
set -eu
: "${MUSICXML_SCHEMA:?Defina MUSICXML_SCHEMA com o caminho para musicxml.xsd}"
xmllint --nonet --noout --schema "$MUSICXML_SCHEMA" "Euterpe/Estudo de técnicas.musicxml"
xmllint --nonet --noout --schema "$MUSICXML_SCHEMA" "Euterpe/Estudo em Mi menor.musicxml"
xmllint --nonet --noout --schema "$MUSICXML_SCHEMA" tests/fixtures/tutorial-tablature.musicxml
xmllint --nonet --noout --schema "$MUSICXML_SCHEMA" "Euterpe/Estudo de claves.musicxml"
xmllint --nonet --noout --schema "$MUSICXML_SCHEMA" "Euterpe/Estudo de articulações.musicxml"
xmllint --nonet --noout --schema "$MUSICXML_SCHEMA" "Euterpe/Estudo de expressão na guitarra.musicxml"
xmllint --nonet --noout --schema "$MUSICXML_SCHEMA" "Euterpe/Estudo de ritmo e comentários.musicxml"
xmllint --nonet --noout --schema "$MUSICXML_SCHEMA" "Euterpe/Estudo de letra e tablatura.musicxml"
xmllint --nonet --noout --schema "$MUSICXML_SCHEMA" "Euterpe/Estudo de compassos, andamento e letra.musicxml"
xmllint --nonet --noout --schema "$MUSICXML_SCHEMA" "Euterpe/Estudo de banda.musicxml"
xmllint --nonet --noout --schema "$MUSICXML_SCHEMA" "Euterpe/Estudo de acordes.musicxml"
