# Kindle Music

Leitor offline de tablaturas MusicXML para Kindle com jailbreak, KUAL e KOReader. Esta primeira versão foi desenvolvida para KOReader v2025.04 e testada na resolução de um Kindle Paperwhite de 12ª geração.

## Instalação

1. Feche o KOReader e conecte o Kindle por USB.
2. Extraia `KindleMusic-v0.1.0.zip` na raiz da memória interna do Kindle. O pacote adiciona as pastas `KindleMusic`, `extensions/kindlemusic` e `koreader/plugins/kindlemusic.koplugin`.
3. Ejete o Kindle com segurança, desconecte o cabo e escolha **Kindle Music** no KUAL.

Também é possível abrir a biblioteca pelo menu **Ferramentas → Mais ferramentas → Kindle Music** do gerenciador de arquivos do KOReader. Na pasta `KindleMusic`, copie músicas com extensão `.musicxml`, `.xml` ou `.mxl`. A música de demonstração já acompanha o pacote.

## Controles

- Na biblioteca, toque no nome de uma música.
- Na tablatura, toque no lado esquerdo da tela para voltar e no lado direito para avançar.
- Use **A−** e **A+** no alto para ajustar o tamanho. O aplicativo procura manter o trecho atual visível.
- Toque em **‹ Biblioteca** para voltar à lista. Feche a lista pelo botão de fechar do KOReader.

## Formatos e limitações

Os arquivos devem conter uma parte para guitarra de seis cordas com as informações de corda e casa em cada nota. O leitor prioriza uma pauta de tablatura com clave TAB e, quando ela não existe, tenta usar a primeira pauta com essas informações. Ele exibe notas, acordes e compassos, com espaço entre as notas conforme a posição musical. O ritmo, pausas e técnicas de execução não são indicados por símbolos nesta versão.

A versão inicial lê partituras `score-partwise` e aceita MusicXML comprimido em MXL. A extração usa o comando `unzip` disponível no ambiente do KOReader. A leitura não acessa a internet.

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
```

`tests/archive.lua` recebe o caminho de um arquivo MXL com a música de demonstração. `tests/koreader_integration.lua` usa as bibliotecas do KOReader v2025.04 e pode testar a interface com o driver SDL `dummy`.
