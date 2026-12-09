# Projeto Lenda (prototipo) - Godot 4.7.2

Etapas feitas: 1 (base e relogio), 2 (jogador na casa), 3 (janela e barricada, com reparo), 4 (vampiro), 5 (combate), 6 (status), 7 (fluxo da partida e telas de fim), 8 (o dia: porta, mapas, coleta, mochila, volta), 9 (rodadas: vampiros por rodada, pular o dia, autosave, continuar), 10 (menus, pausa, tutorial, audio, iluminacao, exportacao).

## Como abrir
1. Na Godot 4.7.2, clique em Importar e escolha `project.godot`. Aperte F5.
2. A cena inicial e `scenes/main.tscn`, que controla o fluxo e carrega a casa PROVISORIA (formas simples).

## Controles (provisorios)
- Mover: WASD ou setas
- Acao: E (perto de uma janela: coloca barricada ou repara a danificada, gastando 1 item)
- Atacar: Espaco ou botao esquerdo do mouse. Trocar de arma: Q
- Usar item: 1 comida, 2 agua, 3 kit de vida
- Inventario (e pular o dia, em 2 passos): I ou Tab
- Pausa: Esc
- De dia, E na porta de baixo da casa abre o menu de destino. Nos mapas, E pega itens, vasculha caixas e usa a saida verde para voltar
- Testes (nao fazem parte do jogo): **F** acelera o relogio 10x; **H** bate 1 golpe na barricada da janela mais proxima; **V** cria um vampiro fora de uma janela aleatoria; **F8** apaga o salvamento e recomeca do zero

## Salvamento
O jogo grava sozinho ao amanhecer de cada rodada (da 2 em diante). No menu inicial, o botao Continuar retoma essa partida. Morrer ou terminar o jogo apaga o salvamento. Teclas de teste (F, H, V, F8) so funcionam no editor, nao no jogo exportado.

## Comecar com itens de teste
Por padrao a partida comeca de maos vazias. Para comecar com armas, comida, agua, kits e barricadas, abra `scenes/main.gd` e troque `DEBUG_START_ITEMS` para `true`.

## Audio
A estrutura esta pronta, mas ainda nao ha arquivos de som. Coloque em `assets/audio/` arquivos chamados `vento`, `musica_noite` e `impacto_barricada` (.ogg, .wav ou .mp3) e eles passam a tocar sozinhos (vento de dia, musica de noite, impacto ao bater na barricada). Os volumes ficam em Opcoes.

## Exportar para Windows
Instale os modelos de exportacao da Godot 4.7.2 (Editor > Gerenciar modelos de exportacao). Depois: Projeto > Exportar > Windows Desktop > Exportar projeto, ou pela linha de comando: `godot --headless --path . --export-release "Windows Desktop" export/ProjetoLenda.exe`. O executavel e unico (os dados vao dentro dele).

## Ajustar valores
Abra `data/game_config.tres` e edite no Inspetor: duracao do dia/noite, horarios,
velocidade do jogador, capacidade da mochila, golpes e reparo da barricada, numeros dos vampiros, fome, sede e cura; as 7 rodadas de vampiros em `data/rounds/`, os mapas em `data/maps/` e as 3 armas em `data/weapons/` (dano, durabilidade, recarga, alcance). Sem mexer em codigo.

## Testes automaticos (opcional)
- Relogio: `godot --headless --path . -s tests/clock_test.gd`
- Casa, jogador e barricadas: `godot --headless --path . res://tests/house_test.tscn`
- Vampiros: `godot --headless --path . res://tests/vampire_test.tscn`
- Combate: `godot --headless --path . res://tests/combat_test.tscn`
- Status (fome, sede, cura): `godot --headless --path . res://tests/status_test.tscn`
- Fluxo (noite, morte, fim, reinicio): `godot --headless --path . res://tests/flow_test.tscn`
- Dia (porta, mapas, coleta, mochila, viagem): `godot --headless --path . res://tests/day_test.tscn`
- Rodadas e pular o dia: `godot --headless --path . res://tests/round_test.tscn`
- Salvamento e continuar: `godot --headless --path . res://tests/save_test.tscn`
- Menus, tutorial, pausa, audio e iluminacao: `godot --headless --path . res://tests/menu_test.tscn`

## Estrutura
autoload/ (singletons) · data/ (valores) · scenes/ (entities, night, day, ui, test) · scripts/ · assets/
