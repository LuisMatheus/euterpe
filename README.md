# Euterpe

Leitor offline de partituras e tablaturas MusicXML para Kindle com jailbreak, KUAL e KOReader. A versão 1.1.1 foi desenvolvida para KOReader v2025.04 e testada na resolução de um Kindle Paperwhite de 12ª geração.

## Instalação

1. Feche o KOReader e conecte o Kindle por USB.
2. Extraia `Euterpe-v1.1.1.zip` na raiz da memória interna do Kindle. O pacote adiciona as pastas `Euterpe`, `extensions/euterpe` e `koreader/plugins/euterpe.koplugin`.
3. Ejete o Kindle com segurança, desconecte o cabo e escolha **Euterpe** no KUAL.

Também é possível abrir a biblioteca pelo menu **Ferramentas → Mais ferramentas → Euterpe** do gerenciador de arquivos do KOReader. Na pasta `Euterpe`, copie músicas com extensão `.musicxml`, `.xml` ou `.mxl`. As músicas de demonstração, incluindo **Estudo de compassos, andamento e letra**, **Estudo de letra e tablatura**, **Estudo de ritmo e comentários**, **Estudo de técnicas**, **Estudo de claves**, **Estudo de articulações** e **Estudo de expressão na guitarra**, acompanham o pacote.

## Controles

- Toque no topo ou deslize para baixo para abrir o menu. Toque fora ou deslize para cima para fechá-lo.
- Toque nas laterais da tela para avançar ou voltar uma página.
- O menu oferece Biblioteca, Legenda, Exibição e Sair. Os botões A− e A+ ficam no rodapé.
- O tamanho e o modo de exibição mantêm o trecho atual visível sempre que possível.

## Atualização de Kindle Music

Feche o KOReader e faça uma cópia de segurança da pasta `KindleMusic`. Copie suas músicas para `Euterpe`, preservando arquivos com o mesmo nome e conteúdo diferente. Instale o pacote e remova os diretórios antigos `extensions/kindlemusic` e `koreader/plugins/kindlemusic.koplugin` para evitar atalhos duplicados. As configurações anteriores são importadas automaticamente quando ainda não houver uma configuração Euterpe correspondente. Mantenha a pasta antiga até conferir todas as músicas.

A imagem de descanso usa uma gravura de 1878 em domínio público, disponível no [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Euterpe_-_the_Greek_muse_of_music_and_lyric_poetry.jpg). Ela aparece enquanto o Euterpe estiver aberto em dispositivos compatíveis.

## Formatos e limitações

Para exibir TAB, o arquivo deve trazer corda e casa para guitarra de seis cordas. A fórmula de compasso aparece em destaque dentro da tablatura no início e nas mudanças. O andamento aparece acima das cordas quando informado no MusicXML. A nota de cada corda aparece à esquerda da linha. Na afinação padrão, a ordem é e B G D A E de cima para baixo. Para outras afinações, o leitor usa as notas declaradas no MusicXML. Arquivos com apenas partitura abrem na primeira pauta compatível, em **Somente partitura**. O leitor prioriza uma pauta de tablatura com clave TAB e, quando ela não existe, tenta usar a primeira pauta com essas informações. Ele exibe notas, acordes, compassos e ritmo abaixo das cordas, incluindo pausas, pontos, barras, tercinas e vozes independentes. São reconhecidos slides, glissandos, hammer-ons, pull-offs, tapping, palhetadas para cima e para baixo, bends e releases, vibrato, harmônicos, notas abafadas, palm mute e ligaduras de duração. A TAB também mostra apogiaturas em tamanho reduzido, casas entre parênteses, slides de entrada e saída, bends fracionários e o trecho indicado por *let ring*. As marcações dependem das informações preservadas pelo exportador MusicXML.

Em acordes, o número pequeno junto à seta de bend indica a corda. As posições das técnicas e o traçado das figuras são adaptados à tela do Kindle. As indicações textuais de palm mute e vibrato são reconhecidas quando expressas de forma inequívoca. Elementos que o arquivo não contém não são inferidos. A representação de grupos rítmicos complexos e notações específicas pode variar conforme o arquivo de origem.

A pauta mostra claves de sol, fá e dó, armaduras, acidentes, ligaduras, andamento, cifras e indicações de oitava quando presentes. Também são reconhecidos pausas, repetições, dinâmicas e reguladores, segno, coda, fermata, staccato, tenuto, acentos, trinado, mordente e grupeto. O leitor conserva cifras de quinta como E5, marcas de seção, tremolo de uma nota e os traços das quiálteras. A TAB e a pauta compartilham a posição horizontal das notas. Comentários, seções e cifras presentes no MusicXML aparecem acima do trecho correspondente. Letras associadas às notas no MusicXML aparecem abaixo da TAB, com sílabas alinhadas e versos em linhas separadas. No modo TAB + ritmo, as barras rítmicas ficam abaixo das cordas e são inferidas por tempo quando o arquivo não contém essa informação. Se só houver TAB, a pauta usa as alturas do arquivo ou calcula pelas cordas, casas, afinação e capotraste. Use a edição MusicXML para leitura. O PDF serviu de referência de layout.

O leitor aceita partituras `score-partwise` e aceita MusicXML comprimido em MXL. A extração usa o comando `unzip` disponível no ambiente do KOReader. A leitura não acessa a internet.

## Remoção

Com o KOReader fechado, remova `extensions/euterpe` e `koreader/plugins/euterpe.koplugin`. A pasta `Euterpe` contém suas músicas e pode ser preservada. A configuração de tamanho fica nas configurações do KOReader.

## Desenvolvimento e licença

O aplicativo é distribuído sob a licença MIT. O parser [SLAXML](https://github.com/Phrogz/SLAXML) é incluído sob sua própria licença MIT em `koreader/plugins/euterpe.koplugin/SLAXML-LICENSE.txt`. O arquivo em `tests/fixtures` é o [exemplo oficial MusicXML do W3C](https://github.com/w3c/musicxml/blob/gh-pages/docs/src/data/examples/musicxml/tutorial-tablature.musicxml).

Para executar os testes locais com LuaJIT:

```sh
export LUA_PATH='koreader/plugins/euterpe.koplugin/?.lua;;'
luajit tests/musicxml.lua
luajit tests/official.lua
luajit tests/layout.lua
luajit tests/techniques.lua
luajit tests/scorexml.lua
luajit tests/score_symbols.lua
luajit tests/guitar_expression.lua
luajit tests/rhythm_annotations.lua
luajit tests/lyrics.lua
luajit tests/meter_tempo.lua
```

`tests/archive.lua` recebe o caminho de um arquivo MXL com a música de demonstração. `tests/koreader_integration.lua` usa as bibliotecas do KOReader v2025.04 e pode testar a interface com o driver SDL `dummy`.

A fonte musical [Bravura](https://github.com/steinbergmedia/bravura) é distribuída sob a SIL Open Font License 1.1, incluída no pacote. O teste gráfico `tests/koreader_score.lua` usa o KOReader v2025.04 e as variáveis `EUTERPE_PLUGIN_PATH`, `EUTERPE_DEMO` e `EUTERPE_SCORE_DEMO`.
