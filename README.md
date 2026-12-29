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

## Controlador de movimentação e parkour (base inicial)
- Controlador baseado em CharacterBody3D, com estados explícitos: Idle, Run, Sprint, Jump, CoyoteJump, Fall, Slide, Vault, WallRun, Mantle, Landing e Blocked.
- Coyote Time e Jump Buffer independentes, com temporização na física.
- Altura variável de salto por liberação antecipada do botão.
- Aceleração no chão, controle aéreo e preservação parcial do momento ao sair de uma borda.
- Detecção de obstáculos em leque, em quatro alturas, com consultas sob demanda.
- Slide com cápsula de colisão reduzida; Vault e Mantle com impulsos temporizados iniciais.
- Rail Run contextual: trilhos são objetos no grupo `parkour_rail`, com eixo local -Z indicando o sentido principal.
- Vault e Mantle usam trajetória quadrática validada por consulta de espaço livre e deslocamento com colisão.
- Slide só recupera a cápsula em pé quando há espaço livre acima do jogador.
- Controles touchscreen multitouch: analógico virtual, pulo, corrida, slide e ação contextual; arrasto no lado direito controla a câmera.
- Interpolação física habilitada com simulação a 60 Hz; o visual do personagem usa ramo sem interpolação para suavização independente.
- Configurações exportadas em PlayerMovementConfig.
- Câmera, FOV e movimento visual atualizados separadamente em _process-equivalente (apresentação), sem alterar a velocidade física.

Controles provisórios para computador:
- WASD: movimentar.
- Espaço: pular.
- Shift: correr.
- Ctrl: deslizar.
- E: tentar Vault/Mantle contextual.
- Mouse: girar a câmera.
- Esc: liberar o mouse.

Os controles mobile e as animações finais ainda precisam ser integrados e validados no dispositivo. A classificação dos obstáculos e os movimentos de transposição são uma primeira implementação e exigem testes em cenários reais antes de homologação.

## Validação
- Teste automatizado `tests/world_region_smoke_test.gd`: verifica criação da malha, colisão, orientação da superfície do rio, vegetação agrupada, continuidade de altura entre regiões, restauração de descoberta, carregamento incremental e descarregamento de regiões distantes.
- O workflow do GitHub Actions executa importação headless, smoke test do mundo, teste físico de salto/aterrissagem/slide/colisão e inicialização da cena principal.
- O código também é revisado estaticamente e os arquivos são conferidos após o envio. O ambiente de trabalho não possui Godot instalado; portanto, ainda é necessário importar e executar o projeto no Godot 4.4.1 ou compatível, conferir colisões e testar no Moto G53 5G.

## Escopo atual
A fase atual mantém o mapa procedural, a geografia, as estruturas e o streaming como base. O controlador inicial de movimentação/parkour está isolado em uma branch de desenvolvimento para validação, sem introduzir combate, progressão ou sistemas secundários. Próximas etapas: validar o controlador no Godot, ajustar a detecção de obstáculos e integrar animações e controles mobile.
