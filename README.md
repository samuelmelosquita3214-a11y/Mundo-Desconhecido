# Mundo Desconhecido

Projeto de exploração 3D em Godot 4. A fase atual está dedicada exclusivamente à construção do mundo: regiões, biomas, relevo, vegetação, marcos de exploração e carregamento progressivo.

## Direção técnica
- Renderizador Compatibility para ampliar a compatibilidade mobile.
- Mundo dividido em regiões determinísticas de 64 metros.
- Grade de regiões carregada ao redor do jogador.
- Carregamento de uma região por quadro para reduzir picos de processamento.
- Terreno procedural contínuo entre limites das regiões.
- Quatro famílias de ambiente: pradarias, florestas, terras secas e áreas elevadas.
- Vegetação agrupada com MultiMesh para reduzir chamadas de desenho.
- Pedras e ruínas com colisão física.
- Geração determinística: a mesma coordenada produz o mesmo cenário.

## Controles provisórios para computador
- WASD: movimentar.
- Espaço: pular.
- Mouse: girar a câmera.
- Esc: liberar o mouse.

Os controles são apenas ferramentas provisórias para percorrer e inspecionar o mapa. Não fazem parte do foco atual de desenvolvimento.

## Validação automática
O GitHub Actions está configurado para importar o projeto em modo headless com Godot 4.4.1 e tentar iniciar a cena principal quando houver alterações na branch principal ou em pull requests.

## Escopo atual
Não desenvolver parkour, combate, progressão ou sistemas secundários nesta fase. O foco permanece no mapa: ampliar biomas, melhorar a silhueta do terreno, criar pontos de interesse e preparar o streaming para Android, especialmente o Moto G53 5G.
