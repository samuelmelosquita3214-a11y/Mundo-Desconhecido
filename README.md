# Mundo Desconhecido

Jogo de exploração 3D em Godot 4, com foco em jogabilidade fluida, leitura visual clara e desempenho em Android intermediário.

## Base técnica
- Renderizador Compatibility para ampliar a compatibilidade mobile.
- Mundo dividido em regiões determinísticas de 64 metros.
- Carregamento progressivo de uma grade de regiões ao redor do jogador.
- Terreno procedural leve com colisão por região.
- Controlador inicial em terceira pessoa; o parkour será construído sobre esta base.

## Controles provisórios para computador
- WASD: movimentar.
- Espaço: pular.
- Mouse: girar a câmera.
- Esc: liberar o mouse.

As ações de entrada são criadas automaticamente na inicialização.

## Próximas etapas
1. Validar e aprimorar a geração do mapa.
2. Criar movimentação contextual e sistema de parkour.
3. Adicionar animações e feedback visual.
4. Otimizar streaming, colisões e renderização para Android.
