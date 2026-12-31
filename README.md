# Mundo Desconhecido

Projeto 3D de exploração com movimentação e parkour contextual, desenvolvido em Godot 4. A versão atual é uma arena compacta de validação, separada dos sistemas de mundo procedural.

## Controles

### PC
- **WASD:** movimentar.
- **Alt:** caminhar; **Shift:** sprintar.
- **Mouse:** controlar a câmera.
- **Ctrl:** slide.
- **E:** interagir com o objeto destacado pela mira.
- **R:** retornar ao ponto inicial.
- O parkour contextual é automático: Vault, Mantle, salto de vãos, Wall Run e Rail Run não exigem botão de ação.

### Touchscreen
- **Analógico virtual esquerdo:** movimentação.
- Inclinação do analógico: caminhada/corrida progressiva.
- **CORRER:** manter pressionado para sprintar.
- **SLIDE:** deslizar e conservar embalo.
- **USAR:** interagir com o objeto destacado pela mira.
- **PULAR:** salto manual quando não houver travessia contextual automática.
- **Arrastar no lado direito:** controlar a câmera.
- Vault, Mantle, saltos de vãos, Wall Run e Rail Run são acionados automaticamente pela leitura do ambiente.

## Personagem e animação
- Rig procedural articulado de baixo custo, construído com primitivas 3D.
- Repouso com respiração sutil de 3,2 s; caminhada (1,05 s), corrida (0,68 s) e sprint (0,56 s) usam cadências distintas.
- BlendSpace mapeado às velocidades de caminhada (3,0), corrida (6,5) e sprint (9,5), evitando que o clipe de corrida fique fora da faixa normal de movimento.
- Joelhos flexionam para trás no eixo local validado, com limite de 0° a 135°.
- Braços em contra-movimento às pernas e cotovelos flexionados na corrida.
- Pés com fases de contato, apoio, propulsão e balanço aproximadas.
- Comprimentos dos segmentos das pernas compatíveis com a altura do personagem e alvos de tornozelo posicionados acima do piso; os pole vectors ficam atrás e na altura aproximada dos joelhos.
- IK das pernas é aplicado suavemente apenas em repouso para assentar os pés; durante WALK/RUN/SPRINT e travessias, a animação controla a passada sem alvos fixos anulando o movimento.
- Pelve e tórax com contra-rotação, inclinação lateral e oscilação vertical suavizada.
- Clipes de ação coreografados em cinco fases para Slide, Jump, Fall, Vault, Mantle, Wall Run, Rail Run, Landing e reação Blocked; cada ação possui postura própria de tronco, tórax, cabeça, braços, pernas e pelve.
- Ações de execução única usam interpolação cúbica para desacelerar nas poses-chave e acelerar entre elas; ciclos e locomoção permanecem lineares para reduzir o custo de animação no mobile.
- WALK/RUN/SPRINT animam a elevação alternada dos pés na fase de balanço (0,08/0,14/0,16 m), com retorno à altura de apoio na fase oposta.
- A duração dos clipes Slide, Vault, Mantle e Landing acompanha a duração dos estados físicos, evitando que o personagem volte à locomoção antes de concluir a ação.
- Queda, Wall Run e Rail Run usam ciclos contínuos; Slide, Jump, Vault, Mantle e Landing são clipes de execução única, sem reinício abrupto.
- Testes de regressão verificam duração, repetição, quantidade de chaves e diferença entre as poses centrais de Slide, Vault e Mantle.
- A cápsula física é independente do rig visual.

## Parkour e física
- Controlador CharacterBody3D com estados explícitos.
- Aceleração e desaceleração suavizadas.
- Janela curta de tolerância de salto (coyote time) e buffer de entrada para saltos mais consistentes, sem alterar a altura ou a velocidade-base do salto.
- Slide com cápsula reduzida e restauração condicionada ao espaço livre.
- Vault e Mantle com trajetória interpolada, altura inicial proporcional ao obstáculo, ajuste adaptativo do arco e verificações de espaço pela cápsula real.
- Detecção de passagens baixas separada da detecção de obstáculos escaláveis, preservando o uso explícito do Slide.
- Detecção de obstáculos baseada na distância real da primeira colisão, evitando falhas de Vault/Mantle quando o obstáculo está mais próximo.
- Salto automático de vãos condicionado à existência de piso próximo, superfície de aterrissagem válida e espaço livre para a cápsula inteira.
- Animação própria de Rail Run e inclinação visual suave durante mudanças de direção.
- Salto automático de vãos somente quando há superfície de aterrissagem detectada.
- Wall Run e Rail Run com detecção ambiental, condições de entrada/saída e estados de animação independentes.
- Wall Jump com impulso para longe da parede e componente vertical, permitindo continuar o fluxo sem uma queda passiva.
- Câmera com inclinação sutil no Wall Run e no Slide, além de FOV contextual para ações de velocidade e travessia.
- Rail Run com transição vertical suave até a altura útil do trilho, sem teletransporte do personagem.
- Renderizador Compatibility e física configurada a 60 Hz.

## Desempenho e geração do mundo
- A geração das regiões é distribuída em lotes para reduzir picos de processamento.
- A malha de terreno reutiliza uma grade compacta de alturas para construir vértices e normais, evitando chamadas repetidas de cálculo trigonométrico.
- A cena principal de validação não instancia o mundo procedural completo, preservando recursos durante o teste de parkour.

## Sistema de fluxo e pontuação
- HUD de primeira pessoa com pontuação, combo, último movimento e cronômetro.
- Portal inicial inicia a tentativa e portal final encerra o cronômetro; a pontuação só conta durante a rota cronometrada.
- Vault, Mantle, Wall Run, Rail Run, Slide e saltos adicionam pontos com multiplicador crescente.
- Aterrissagens após movimentos aéreos concedem bônus; colisões que interrompem o fluxo encerram o combo.
- O multiplicador tem limite configurável e janela de encadeamento para recompensar rotas fluidas sem pontuação infinita.
- A pontuação é local à sessão e pode ser reiniciada junto com o teste.

## Arena de teste
A arena temporária possui faixas separadas para Vault e Mantle, Slide sob passagem baixa, salto de vãos com plataformas de aterrissagem, Wall Run e Rail Run, câmera, colisão, reset e HUD.

Os sistemas de mundo procedural permanecem no projeto, mas não são instanciados na cena principal de teste para reduzir a carga.

## Requisitos
- Godot **4.4.1 Standard** (sem .NET).
- Renderizador **Compatibility**.
- Cena principal: scenes/main.tscn.

## Interação com o ambiente
- `FirstPersonInteractor` faz uma consulta de raio a partir da câmera, com alcance configurável, máscara de colisão e atualização limitada a 10 vezes por segundo.
- `WorldInteractable` é um componente reutilizável para objetos com modos `toggle`, `open`, `activate` e `pickup` (pegar/soltar com colisão restaurada).
- A mira só seleciona o primeiro objeto atingido; paredes e outros obstáculos bloqueiam a interação.
- Uma interação concluída aciona uma animação curta de alcance da mão direita no viewmodel, com movimento de apoio da mão esquerda.
- O prompt contextual aparece na HUD e o jogador pode usar E no PC ou USAR no touchscreen.
- A arena inclui interruptor, porta, caixa transportável e terminal de ativação para validar alternância, abertura/fechamento, pegar/soltar e ativação única.
- Os testes automatizados verificam seleção, alcance, bloqueio por obstáculos, alternância, abertura/fechamento, ativação única, transporte e restauração de colisão.

## Validação automatizada
O workflow do GitHub Actions executa importação/análise dos recursos, smoke test do mundo procedural, testes de colisão e transições do parkour, testes da arena e do rig, testes de controles touchscreen/multitouch, consistência física em 30/60/120 Hz e inicialização breve da cena principal.

A aprovação do CI confirma parsing e testes automatizados no ambiente Linux. Ela não substitui o teste visual no aparelho Android real; FPS, latência de toque, câmera e qualidade das animações ainda precisam ser avaliados no Moto G53 5G.

## Executar no Godot
1. Extraia o ZIP do projeto.
2. No Godot Project Manager, escolha **Importar**.
3. Selecione o arquivo project.godot extraído.
4. Aguarde a importação e pressione **F6** ou **F5**.
5. Para testar no PC, use WASD, mouse, Shift, Ctrl e R.

Consulte TESTE_MANUAL.md para o roteiro detalhado.
