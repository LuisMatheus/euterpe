# Euterpe

Leitor offline de partituras e tablaturas MusicXML para Kindle com jailbreak, KUAL e KOReader. A versão 1.5.0 foi desenvolvida para KOReader v2025.04 e testada em emulador.

## Instalação

1. Feche o KOReader e conecte o Kindle por USB.
2. Extraia `Euterpe-v1.5.0.zip` na raiz da memória interna do Kindle. O pacote adiciona as pastas `Euterpe`, `extensions/euterpe` e `koreader/plugins/euterpe.koplugin`.
3. Ejete o Kindle com segurança, desconecte o cabo e escolha **Euterpe** no KUAL.

Também é possível abrir a biblioteca pelo menu **Ferramentas → Mais ferramentas → Euterpe** do gerenciador de arquivos do KOReader. Na pasta `Euterpe`, copie músicas com extensão `.musicxml`, `.xml` ou `.mxl`. As músicas de demonstração, incluindo **Estudo de acordes**, **Estudo de banda**, **Estudo de compassos, andamento e letra**, **Estudo de letra e tablatura**, **Estudo de ritmo e comentários**, **Estudo de técnicas**, **Estudo de claves**, **Estudo de articulações** e **Estudo de expressão na guitarra**, acompanham o pacote.

## Biblioteca por pastas

Copie músicas e pastas para `Euterpe` pelo USB ou use **Opções → Nova pasta**. Toque em uma pasta para abri-la e em **Voltar** para subir um nível. A última pasta é lembrada entre sessões. Segure uma música para renomear, mover ou selecionar várias. Ao selecionar, abra a pasta de destino e toque em **Mover para cá**. Arquivos existentes não são substituídos. **Organizar exemplos** oferece a separação dos arquivos originais em Estudos e Coletâneas após confirmação.

## Controles

- Toque no topo ou deslize para baixo para abrir o menu. Toque fora ou deslize para cima para fechá-lo.
- Toque nas laterais da tela para avançar ou voltar uma página.
- O menu oferece Biblioteca, Legenda, Exibição, Sair, Instrumentos e Treino. Os botões A− e A+ ficam no rodapé. Toque em Treino no rodapé para abrir ou fechar a barra de controles.
- O tamanho e o modo de exibição mantêm o trecho atual visível sempre que possível.

## Instrumentos e ajustes

No menu superior, escolha **Instrumentos** para alternar entre as partes compatíveis do arquivo. O trecho atual permanece visível. O instrumento escolhido é lembrado para cada música. A letra da primeira parte com letra é mostrada também sob a TAB quando possível.

Toque no centro do rodapé ou deslize de baixo para cima para abrir os ajustes. As abas oferecem o modo contínuo, espaçamento entre blocos, margens, letra vocal, orientação, DPI, iluminação, modo noturno e atualização da tela. O DPI afeta todo o KOReader e requer reinicialização. As demais opções de tela dependem do aparelho.

Na aba de marcadores, adicione um marcador ao trecho aberto ou mantenha um compasso pressionado. A lista permite abrir um marcador e, ao mantê-lo pressionado, renomeá-lo ou excluí-lo. Os marcadores acompanham os arquivos movidos pela biblioteca do Euterpe.

Na aba de virada automática, escolha zero, um ou dois compassos de preparo e inicie a leitura pelo andamento do arquivo. Se faltar andamento, informe o BPM manualmente. A virada acompanha mudanças de andamento e repetições simples. Saltos complexos geram um aviso e são percorridos na ordem escrita. A navegação manual, a abertura dos menus e a suspensão pausam a virada. O preparo exibe a contagem na tela. Um indicador acompanha as notas ou compassos, conforme a opção escolhida em Treino.

## Modo treino

Toque em **Treino**, escolha a seleção por nota ou compasso e marque os pontos A e B tocando no trecho. Use as setas do rodapé para mudar de página durante a seleção. Escolha **Velocidade** para definir de 25% a 200% ou **Ajustar BPM inicial** para definir o andamento do início. A velocidade acompanha proporcionalmente as mudanças de andamento da música. Toque em **Iniciar** para repetir o trecho, com a contagem de preparo antes de cada volta. O contador indica a volta atual.

Use os botões na barra de treino para iniciar, pausar, retomar ou parar o acompanhamento. Para acomodar a barra no modo horizontal ou em partitura com TAB, o tamanho da música pode ser reduzido temporariamente e volta ao valor anterior ao fechar a barra. A e B aparecem acima da tablatura e a barra informa o trecho selecionado. A seleção e a velocidade são guardadas por música e instrumento. O treino segue a ordem escrita entre A e B, e uma nova sessão começa pausada. A navegação manual, os menus, a troca de instrumento e a suspensão interrompem ou pausam o acompanhamento.

## Cifras e diagramas

As cifras do MusicXML aparecem acima do ponto correspondente. Quando não houver cifra, o Euterpe procura reconhecer acordes maiores, menores, quintas e sétimas pelas notas simultâneas da mesma voz. A identificação considera a afinação e o capotraste. Quando as notas admitirem mais de um nome, o Euterpe mostra as alternativas, como acontece com algumas inversões de acordes suspensos. Cifras suspensas declaradas no arquivo são exibidas normalmente.

Mantenha pressionada uma cifra ou um acorde na tablatura para abrir o diagrama da posição tocada. O diagrama usa as cordas, casas e digitações fornecidas, sem presumir abafamentos. Se não houver notas suficientes para descrever a posição e o arquivo contiver um diagrama MusicXML, o diagrama declarado será usado. A pressão longa fora de um acorde continua disponível para criar marcadores. A opção **Cifras** nos ajustes de leitura controla sua exibição.

## Atualização de Kindle Music

Feche o KOReader e faça uma cópia de segurança da pasta `KindleMusic`. Copie suas músicas para `Euterpe`, preservando arquivos com o mesmo nome e conteúdo diferente. Instale o pacote e remova os diretórios antigos `extensions/kindlemusic` e `koreader/plugins/kindlemusic.koplugin` para evitar atalhos duplicados. As configurações anteriores são importadas automaticamente quando ainda não houver uma configuração Euterpe correspondente. Mantenha a pasta antiga até conferir todas as músicas.

A imagem de descanso usa uma gravura de 1878 em domínio público, disponível no [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Euterpe_-_the_Greek_muse_of_music_and_lyric_poetry.jpg). Ela aparece enquanto o Euterpe estiver aberto em dispositivos compatíveis.

## Formatos e limitações

Para exibir TAB, o arquivo deve trazer corda e casa para um instrumento de quatro a seis cordas. A fórmula de compasso aparece em destaque dentro da tablatura no início e nas mudanças. O andamento aparece acima das cordas quando informado no MusicXML. A nota de cada corda aparece à esquerda da linha. Na afinação padrão, a ordem é e B G D A E de cima para baixo. Para outras afinações, o leitor usa as notas declaradas no MusicXML. Arquivos com apenas partitura abrem na primeira pauta compatível, em **Somente partitura**. O leitor prioriza uma pauta de tablatura com clave TAB e, quando ela não existe, tenta usar a primeira pauta com essas informações. Ele exibe notas, acordes, compassos e ritmo abaixo das cordas, incluindo pausas, pontos, barras, tercinas e vozes independentes. São reconhecidos slides, glissandos, hammer-ons, pull-offs, tapping, palhetadas para cima e para baixo, bends e releases, vibrato, harmônicos, notas abafadas, palm mute e ligaduras de duração. A TAB também mostra apogiaturas em tamanho reduzido, casas entre parênteses, slides de entrada e saída, bends fracionários e o trecho indicado por *let ring*. As marcações dependem das informações preservadas pelo exportador MusicXML.

Em acordes, o número pequeno junto à seta de bend indica a corda. As posições das técnicas e o traçado das figuras são adaptados à tela do Kindle. As indicações textuais de palm mute e vibrato são reconhecidas quando expressas de forma inequívoca. Elementos que o arquivo não contém não são inferidos. A representação de grupos rítmicos complexos e notações específicas pode variar conforme o arquivo de origem.

A pauta mostra claves de sol, fá e dó, armaduras, acidentes, ligaduras, andamento, cifras e indicações de oitava quando presentes. Também são reconhecidos pausas, repetições, dinâmicas e reguladores, segno, coda, fermata, staccato, tenuto, acentos, trinado, mordente e grupeto. O leitor conserva cifras de quinta como E5, marcas de seção, tremolo de uma nota e os traços das quiálteras. A TAB e a pauta compartilham a posição horizontal das notas. Comentários, seções e cifras presentes no MusicXML aparecem acima do trecho correspondente. Letras associadas às notas no MusicXML aparecem abaixo da TAB, com sílabas alinhadas e versos em linhas separadas. No modo TAB + ritmo, as barras rítmicas ficam abaixo das cordas e são inferidas por tempo quando o arquivo não contém essa informação. Se só houver TAB, a pauta usa as alturas do arquivo ou calcula pelas cordas, casas, afinação e capotraste. Use a edição MusicXML para leitura. O PDF serviu de referência de layout.

O leitor aceita partituras `score-partwise` e aceita MusicXML comprimido em MXL. A extração usa o comando `unzip` disponível no ambiente do KOReader. A leitura não acessa a internet.

## Remoção

Com o KOReader fechado, remova `extensions/euterpe` e `koreader/plugins/euterpe.koplugin`. A pasta `Euterpe` contém suas músicas e pode ser preservada. A configuração de tamanho fica nas configurações do KOReader.

## Euterpe Studio

O [Euterpe Studio](https://github.com/LuisMatheus/euterpe-studio), agora em um projeto separado, oferece importação de imagens e PDFs, revisão de tablaturas, sugestões de cifras, validação e comparação de arquivos MusicXML em um aplicativo local executado com Docker. As sugestões devem ser conferidas antes da exportação.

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
luajit tests/parts.lua
luajit tests/bass.lua
luajit tests/timing.lua
luajit tests/chords.lua
luajit tests/practice.lua
luajit tests/measure_rest.lua
luajit tests/continuous.lua
luajit tests/songstate.lua
```

`tests/archive.lua` recebe o caminho de um arquivo MXL com a música de demonstração. `tests/koreader_integration.lua` usa as bibliotecas do KOReader v2025.04 e pode testar a interface com o driver SDL `dummy`.

A fonte musical [Bravura](https://github.com/steinbergmedia/bravura) é distribuída sob a SIL Open Font License 1.1, incluída no pacote. O teste gráfico `tests/koreader_score.lua` usa o KOReader v2025.04 e as variáveis `EUTERPE_PLUGIN_PATH`, `EUTERPE_DEMO` e `EUTERPE_SCORE_DEMO`.
