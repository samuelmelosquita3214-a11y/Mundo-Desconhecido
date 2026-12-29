# Mundo Desconhecido

Projeto de exploração 3D em Godot 4. A fase atual está dedicada exclusivamente à construção da escala, geografia, estruturas, obstáculos e interatividade básica do mundo.

## Escala planejada
- Regiões de 64 × 64 metros.
- Área inicial delimitada: 64 × 64 regiões, equivalente a 4.096 × 4.096 metros (16,78 km²).
- Quatro paredes físicas invisíveis impedem a saída do mapa; os limites são calculados a partir do tamanho configurado.
- O tamanho pode ser ampliado ajustando `planned_world_regions`; as regiões continuam sendo geradas sob demanda.
- Grade local padrão de 3 × 3 regiões, ajustável no WorldManager.

## Sistemas de mapa existentes
- Terreno procedural contínuo entre limites das regiões.
- Quatro famílias ambientais: pradarias, florestas, terras secas e áreas elevadas.
- Relevo com ondulações, colinas e cadeias de montanhas procedurais.
- Um rio sinuoso com leito rebaixado, gerado por coordenadas globais para continuar entre regiões.
- Lagos ocasionais com pequenas bacias naturais; as depressões são calculadas também nas regiões vizinhas para evitar degraus nas bordas.
- Pedras e ruínas com colisão.
- Três variações de estruturas antigas: arco de pedra, círculo de pilares e torre parcialmente desmoronada.
- Vegetação agrupada com MultiMesh por região.
- Pontos de interesse em algumas regiões; aproximar-se de uma ruína revela a indicação “LOCAL DESCOBERTO” e emite o sinal point_of_interest_discovered.
- O estado de descoberta permanece durante a sessão mesmo quando a região é descarregada e carregada novamente; ainda não é persistido entre partidas.
- Geração determinística por coordenadas.

## Streaming e desempenho
- Uma região vizinha é criada por quadro por padrão.
- Resolução padrão de terreno: 24 divisões por lado, com ajuste no inspetor.
- A região central é criada imediatamente para evitar iniciar sem terreno sob o jogador.
- Regiões fora da área necessária são removidas.
- Renderizador Compatibility para ampliar a compatibilidade com dispositivos móveis.
- MultiMesh é mantido local a cada região, evitando um único lote de instâncias espalhado por todo o mundo.

## Controles provisórios para computador
- WASD: movimentar.
- Espaço: pular.
- Mouse: girar a câmera.
- Esc: liberar o mouse.

Os controles são apenas ferramentas provisórias para percorrer e inspecionar o mapa. Não fazem parte do foco atual de desenvolvimento.

## Validação
- Teste automatizado `tests/world_region_smoke_test.gd`: verifica criação da malha, colisão, orientação da superfície do rio, vegetação agrupada, continuidade de altura entre regiões, restauração de descoberta, carregamento incremental e descarregamento de regiões distantes.
- O workflow do GitHub Actions executa o teste após importar o projeto.
- O código também é revisado estaticamente e os arquivos são conferidos após o envio. O ambiente de trabalho não possui Godot instalado; portanto, ainda é necessário importar e executar o projeto no Godot 4.4.1 ou compatível, conferir colisões e testar no Moto G53 5G.

## Escopo atual
Não desenvolver parkour, combate, progressão ou sistemas secundários nesta fase. O foco permanece em ampliar e estruturar o mapa, distribuir obstáculos e pontos de interesse, e preparar o streaming para Android.
