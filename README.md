# Mundo Desconhecido

Jogo de exploração 3D em Godot 4, com foco em jogabilidade fluida, leitura visual clara e desempenho em Android intermediário.

## Base técnica
- Renderizador Compatibility para ampliar a compatibilidade mobile.
- Mundo dividido em regiões determinísticas de 64 metros.
- Carregamento progressivo de uma grade de regiões ao redor do jogador.
- Terreno procedural com variação de cor contínua entre regiões.
- Colisão do terreno e das pedras geradas em cada região.
- Controlador inicial em terceira pessoa; o parkour será construído sobre esta base.

## Controles provisórios para computador
- WASD: movimentar.
- Espaço: pular.
- Mouse: girar a câmera.
- Esc: liberar o mouse.

As ações de entrada são criadas automaticamente na inicialização. Os controles de toque para Android serão adicionados em uma etapa própria.

## Validação automática
O GitHub Actions executa uma verificação headless com Godot 4.4.1 ao receber alterações na branch principal ou em pull requests. A verificação importa o projeto e tenta iniciar a cena principal por alguns frames.

## Próximas etapas
1. Ampliar a variedade visual e a estrutura das regiões do mapa.
2. Desenvolver movimentação contextual e sistema de parkour.
3. Adicionar animações e feedback visual.
4. Criar controles de toque para Android.
5. Otimizar streaming, colisões e renderização para o Moto G53 5G.
