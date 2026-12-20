# Kindle Music

Leitor offline de tablaturas MusicXML para Kindle com jailbreak, KUAL e KOReader. A versão 0.2.0 foi desenvolvida para KOReader v2025.04 e testada na resolução de um Kindle Paperwhite de 12ª geração.

## Instalação

1. Feche o KOReader e conecte o Kindle por USB.
2. Extraia `KindleMusic-v0.2.0.zip` na raiz da memória interna do Kindle. O pacote adiciona as pastas `KindleMusic`, `extensions/kindlemusic` e `koreader/plugins/kindlemusic.koplugin`.
3. Ejete o Kindle com segurança, desconecte o cabo e escolha **Kindle Music** no KUAL.

Também é possível abrir a biblioteca pelo menu **Ferramentas → Mais ferramentas → Kindle Music** do gerenciador de arquivos do KOReader. Na pasta `KindleMusic`, copie músicas com extensão `.musicxml`, `.xml` ou `.mxl`. As músicas de demonstração, incluindo **Estudo de técnicas**, acompanham o pacote.

## Controles

- Na biblioteca, toque no nome de uma música.
- Na tablatura, toque no lado esquerdo da tela para voltar e no lado direito para avançar.
- Use **A−** e **A+** no alto para ajustar o tamanho. O aplicativo procura manter o trecho atual visível.
- Toque em **Ritmo** para mostrar ou ocultar a notação rítmica. A opção fica salva.
- Toque em **Legenda** para consultar os símbolos em português. Feche a legenda para retornar à mesma página.
- Toque em **‹ Biblioteca** para voltar à lista. Feche a lista pelo botão de fechar do KOReader.

## Formatos e limitações

Os arquivos devem conter uma parte para guitarra de seis cordas com as informações de corda e casa em cada nota. O leitor prioriza uma pauta de tablatura com clave TAB e, quando ela não existe, tenta usar a primeira pauta com essas informações. Ele exibe notas, acordes, compassos e ritmo abaixo das cordas, incluindo pausas, pontos, barras, tercinas e vozes independentes. São reconhecidos slides, glissandos, hammer-ons, pull-offs, tapping, palhetadas para cima e para baixo, bends e releases, vibrato, harmônicos, notas abafadas, palm mute e ligaduras de duração. As marcações dependem das informações preservadas pelo exportador MusicXML.

Em acordes, o número pequeno junto à seta de bend indica a corda. As posições das técnicas e o traçado das figuras são adaptados à tela do Kindle. As indicações textuais de palm mute e vibrato são reconhecidas quando expressas de forma inequívoca. Elementos que o arquivo não contém não são inferidos. A representação de grupos rítmicos complexos e notações específicas pode variar conforme o arquivo de origem.

O leitor aceita partituras `score-partwise` e aceita MusicXML comprimido em MXL. A extração usa o comando `unzip` disponível no ambiente do KOReader. A leitura não acessa a internet.

## Remoção

Com o KOReader fechado, remova `extensions/kindlemusic` e `koreader/plugins/kindlemusic.koplugin`. A pasta `KindleMusic` contém suas músicas e pode ser preservada. A configuração de tamanho fica nas configurações do KOReader.

## Desenvolvimento e licença

O aplicativo é distribuído sob a licença MIT. O parser [SLAXML](https://github.com/Phrogz/SLAXML) é incluído sob sua própria licença MIT em `koreader/plugins/kindlemusic.koplugin/SLAXML-LICENSE.txt`. O arquivo em `tests/fixtures` é o [exemplo oficial MusicXML do W3C](https://github.com/w3c/musicxml/blob/gh-pages/docs/src/data/examples/musicxml/tutorial-tablature.musicxml).

Para executar os testes locais com LuaJIT:

```sh
export LUA_PATH='koreader/plugins/kindlemusic.koplugin/?.lua;;'
luajit tests/musicxml.lua
luajit tests/official.lua
luajit tests/layout.lua
luajit tests/techniques.lua
```

`tests/archive.lua` recebe o caminho de um arquivo MXL com a música de demonstração. `tests/koreader_integration.lua` usa as bibliotecas do KOReader v2025.04 e pode testar a interface com o driver SDL `dummy`.
