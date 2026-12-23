# Euterpe Studio

O Euterpe Studio reúne ferramentas para transcrever, revisar, validar e comparar tablaturas MusicXML. O processamento é feito localmente, em um computador com Docker e Compose. Nenhum arquivo é enviado a serviços externos.

```sh
cd tools/studio
docker compose up --build
```

Acesse [localhost:3000](http://localhost:3000). O primeiro build baixa os modelos de reconhecimento avançado, o Oemer e suas dependências, com mais de 500 MB de downloads. Para encerrar, pressione Ctrl+C. Os projetos ficam no volume `projects` e continuam disponíveis após reiniciar o container. Não remova o volume sem antes exportar os projetos que deseja guardar. As execuções seguintes podem funcionar offline com a imagem já construída.

## Transcrição e revisão

Importe um PDF, uma imagem PNG ou JPEG, uma imagem colada da área de transferência ou uma tablatura ASCII. Escolha a quantidade de cordas antes de reconhecer uma imagem. O reconhecimento usa texto vetorial quando disponível e combina detecção de linhas com OCR para imagens. Ele processa todas as páginas do PDF e tenta localizar as casas em cada sistema de TAB. Para obter sugestões adicionais de ritmo e técnicas, use **Analisar ritmo e técnicas desta página**. Essa análise usa o modelo open source [Score Reader](https://github.com/Luckolite/Score-Reader), versão 0.2.5, Copyright 2026 Luckolite, distribuído sob [Apache-2.0](https://github.com/Luckolite/Score-Reader/blob/main/LICENSE), em um segundo container local. A análise avançada aceita seis ou sete cordas, e a leitura inicial aceita de quatro a oito.

A imagem aparece com marcadores sobre as notas encontradas. Clique em um marcador para abrir seu compasso, ou clique perto de uma linha para inserir uma nota. Na lista ao lado, edite cordas, casas, duração, notas simultâneas, pausas, ligaduras de duração e técnicas. Figuras pontuadas e quiálteras de três, cinco ou sete notas são exportadas como notação MusicXML. Para uma duração sem figura única, divida-a em eventos e ligue notas de mesma altura. O editor permite incluir comentários, cifras, mudanças de compasso e andamento, adicionar ou remover eventos e compassos, e desfazer alterações. Sugestões de compasso e andamento fornecidas pelo modelo precisam ser aprovadas. Use **Salvar no Studio** para guardar o projeto no volume local do Docker e reabri-lo em **Projetos**. Exporte uma cópia em JSON para backup ou para transferi-lo a outro computador.

O reconhecimento de imagens é aproximado. Revise cada compasso, inclusive os que aparentam estar vazios, e confira os marcadores sobre a imagem. A posição, a casa ou a divisão de compassos podem precisar de correção. O programa sugere durações quando encontra barras rítmicas sob a TAB e indica possíveis símbolos de técnicas e cifras. O modelo pode aproveitar a pauta convencional acima da TAB para sugerir ritmo ou apontar notas ausentes. Quando a altura e o reconhecimento localizado concordam, o Studio sugere a corda e a casa correspondentes. A análise também compara padrões de números repetidos na própria página, usando como referência exemplos compatíveis com o modelo e a afinação informada. Esses padrões podem produzir notas extras ou casas erradas e sempre exigem confirmação. Notas reconhecidas em imagens e notas sem corda e casa precisam ser confirmadas antes da exportação. Após a análise avançada, os marcadores sem correspondência na partitura são destacados para ajudar na revisão, sem remover nada automaticamente. Use **Próxima nota sem correspondência** para encontrá-los. A ausência ou presença de correspondência é apenas uma pista. Após conferir um compasso, use **Confirmar notas deste compasso** para confirmar suas notas de uma vez. Confirme ou corrija cada sugestão durante a revisão. Ritmos estimados pelo modelo sem evidência escrita não são aplicados. O reconhecimento avançado pode demorar mais na primeira página. Ritmos e técnicas sem evidência precisam ser informados manualmente. Confirme afinação, capotraste e durações antes de exportar. A opção de aplicar uma duração a todos os eventos serve apenas para trechos realmente uniformes.

A afinação é informada em números MIDI, da corda mais aguda à mais grave. Por exemplo, 64,59,55,50,45,40 corresponde à guitarra em afinação padrão. Uma nota abafada precisa de uma casa confirmada. Arquivos originais permanecem intactos.

## Modelo opcional para guitarra

O botão **Analisar com modelo de guitarra** usa o [Guitar Tab OMR](https://huggingface.co/kk9293/guitar-tab-omr) em um serviço local separado. Ele é opcional porque a página do modelo informa `license: other` sem detalhar os termos, e o repositório de inferência não informa uma licença. Consulte os termos do autor antes de usar. Os pesos e o código do modelo não fazem parte deste repositório; o build do perfil os baixa das fontes oficiais, fixa as versões e verifica seus hashes. Nenhum arquivo de música é enviado à internet.

Para ativar o perfil, na pasta `tools/studio`, execute:

```sh
docker compose --profile guitar-model up -d --build
```

Importe uma imagem ou PDF na aba **Transcrição**, selecione a página e clique em **Analisar com modelo de guitarra**. O Studio recorta os sistemas reconhecidos e oferece o resultado como um novo projeto, sem substituir o original salvo. Para voltar ao projeto anterior antes de abrir outro arquivo, use **Desfazer**. Em PDFs com várias páginas, analise cada página e use **Adicionar página ao projeto** para reunir os resultados sem apagar os compassos já revisados. O modelo aceita somente guitarra de seis cordas e funciona melhor com tablaturas digitais nítidas. Notas e ritmos são sugestões e devem ser confirmados. Se a duração sugerida exceder a fórmula de compasso, o Studio sinaliza o problema e impede a exportação até que seja corrigido. A ordem de cordas do modelo é convertida para o padrão MusicXML. O modelo não retorna coordenadas de cada nota, portanto as sugestões não recebem marcadores precisos sobre a imagem; compare cada compasso na lista com a página original. Técnicas e símbolos sem conversão ficam indicados para revisão, e compassos vazios ou ausentes também devem ser conferidos.

A análise roda em CPU e pode levar alguns minutos. O primeiro build baixa mais de 190 MB de pesos, além das dependências de PyTorch. Para desligar o perfil, pare os serviços com `docker compose --profile guitar-model down` e inicie o projeto normalmente com `docker compose up -d`.

## Partitura convencional com Oemer

A aba **Partitura** usa [Oemer](https://github.com/BreezeWhite/oemer) 0.1.8, distribuído sob a licença MIT, para produzir uma partitura MusicXML a partir de uma imagem ou de uma página de PDF. Escolha a página, reconheça, revise e baixe o arquivo ou abra-o na validação. A opção de correção de inclinação pode ajudar em fotos. Oemer usa um serviço Docker separado, sem acesso à internet durante o processamento; seus modelos são baixados e verificados na construção da imagem. Em CPU a análise pode levar vários minutos por página e consumir vários gigabytes de memória.

O Oemer foi treinado para partituras convencionais impressas. Ele não identifica casas, cordas ou outros dados específicos de tablatura; para TAB, use a aba **Transcrição**. Partituras manuscritas e imagens de baixa qualidade podem não funcionar. O resultado precisa de revisão, incluindo notas, compassos, acidentes e durações. O Studio corrige a ordem de elementos gerados pelo Oemer e remove o andamento padrão de 90 BPM, que o Oemer não extrai da imagem. Informe o andamento correto em um editor MusicXML quando necessário.

## Harmonia

A ferramenta examina notas que soam simultaneamente nas diferentes partes sincronizadas por compasso e posição. A pontuação combina cobertura das notas, notas características presentes e apoio da nota mais grave. Ela é uma heurística, não uma probabilidade calibrada.

Cifras existentes são preservadas. A inserção automática exige o limite escolhido, todas as notas características, evidência de ataques simultâneos ou de um arpejo repetido e uma vantagem de 0,10 sobre a outra hipótese completa. Arpejos também são analisados em janelas de até dois tempos, e passagens sem evidência suficiente ficam no relatório para que você aprove as cifras desejadas. Confira os acordes com atenção, em especial em solos, passagens cromáticas e inversões.

## Validação e comparação

A validação usa o esquema MusicXML 4.0 incluído, além de verificar duração, posições de corda e casa, afinação e algumas técnicas incompletas. O esquema oficial foi obtido do projeto W3C MusicXML 4.0, e os caminhos dos dois arquivos importados foram ajustados para funcionar offline. A comparação informa os compassos alterados e lista alterações em notas, ritmo, técnicas, cifras, andamento, afinação, letra e outras indicações. Arquivos `.mxl` também podem ser abertos para análise, validação e comparação.

## Linha de comando

Monte uma pasta do computador como `/data`. Com a imagem já construída, os comandos funcionam offline.

```sh
docker compose run --rm -v "$PWD/minhas-musicas:/data" studio python cli.py import /data/imagem.png -o /data/projeto.json --strings 6
docker compose run --rm -v "$PWD/minhas-musicas:/data" studio python cli.py export /data/projeto.json -o /data/musica.musicxml
docker compose run --rm -v "$PWD/minhas-musicas:/data" studio python cli.py chords /data/musica.musicxml -o /data/com-cifras.musicxml
docker compose run --rm -v "$PWD/minhas-musicas:/data" studio python cli.py validate /data/musica.musicxml
docker compose run --rm -v "$PWD/minhas-musicas:/data" studio python cli.py diff /data/antes.musicxml /data/depois.musicxml
```

Também é possível importar texto ASCII com o comando `import`. O relatório de cifras é escrito no terminal. A saída deve ter um nome diferente e ainda não existir. Assim, os arquivos de entrada e outros arquivos existentes são preservados.

## Testes

```sh
docker compose run --rm -v "$PWD/tests:/app/tests:ro" studio python -m unittest discover -s tests -v
docker run --rm --network none -v "$PWD:/app:ro" -w /app node:22-alpine node tests/model_merge.js
```

Os testes usam exemplos originais de tablatura. O teste opcional de OCR em imagens sintéticas roda com `docker compose run --rm -v "$PWD/tests:/app/tests:ro" studio python tests/benchmark_ocr.py`. O teste `tests/benchmark_model_assisted.py` mede cenários de baixa resolução com sugestões de altura ideais e informa também o total de candidatos. Esse teste não mede o desempenho real do modelo nem garante precisão em imagens arbitrárias. O esquema MusicXML é fornecido sob os termos indicados nos próprios arquivos da pasta `schema`. O modelo e suas dependências mantêm suas próprias licenças e avisos, incluindo os [avisos de terceiros do Score Reader](https://github.com/Luckolite/Score-Reader/blob/main/THIRD_PARTY_NOTICES.md).
