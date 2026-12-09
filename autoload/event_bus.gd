extends Node
## Sinais globais. As cenas se comunicam por aqui, sem depender umas das outras.

# Tempo e fases
signal hora_mudou(hora: float)
signal dia_comecou(rodada: int)
signal noite_comecou(rodada: int)
signal ultima_noite_terminou

# Status do jogador
signal vida_mudou(valor: float)
signal fome_mudou(valor: float)
signal sede_mudou(valor: float)

# Reservado para a v2 (sanidade). Emitido, mas ainda sem ouvintes na v1.
signal sanidade_mudou(valor: float)

# Inventario
signal inventario_mudou

# Barricadas
signal barricada_atingida

# Armas
signal arma_mudou
signal arma_quebrou(arma_id: String)

# Dia: sair de casa e voltar
signal menu_destino_pedido
signal volta_pedida

# Morte
signal jogador_morreu(causa: String)
