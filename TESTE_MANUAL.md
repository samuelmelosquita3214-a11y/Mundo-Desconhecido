# Teste manual — Mundo Desconhecido

## Requisitos

- Godot **4.4.1** (versão padrão, sem .NET).
- Abrir o projeto pela pasta que contém `project.godot`.
- Renderizador configurado como **Compatibility** (`gl_compatibility`), já definido no projeto.

## Executar no computador

1. Baixe a branch `feature/parkour-movement-architecture` do repositório.
2. No Godot Project Manager, escolha **Importar** e selecione o arquivo `project.godot`.
3. Abra o projeto e aguarde a importação de recursos terminar.
4. Pressione **F6** para executar a cena atual ou **F5** para executar o projeto (a cena principal já está configurada).
5. Clique com o botão esquerdo na janela para capturar o mouse. Use **Esc** para liberar.

### Teclas

| Ação | Tecla |
|---|---|
| Movimentar | W A S D |
| Caminhar | Alt |
| Olhar ao redor | Mouse |
| Sprint | Shift |
| Slide | Ctrl |
| Interagir | E |
| Voltar ao ponto inicial | R |

## Executar no Android / Moto G53 5G

O repositório possui um preset Android ARM64 (export_presets.cfg) e um fluxo de compilação automática (.github/workflows/android-apk.yml). O fluxo prepara Java 17, Android SDK e os modelos de exportação do Godot 4.4.1, executa a bateria de testes e só então tenta gerar o APK de depuração.

1. Abra a aba **Actions** do repositório.
2. Selecione **Android APK build**.
3. Toque em **Run workflow** e escolha a branch feature/parkour-movement-architecture.
4. Aguarde o fluxo terminar. O APK só será publicado como artefato se importação, testes e exportação forem concluídos.
5. Baixe o artefato **Mundo-Desconhecido-Android-APK**, extraia o APK e abra-o no Moto G53 5G.
6. Se o Android solicitar, autorize a instalação para o aplicativo usado para abrir o arquivo.
7. Abra o jogo na orientação paisagem e teste os controles abaixo.

> **Estado atual:** o processo automático está configurado, mas ainda não há um APK cuja exportação e instalação tenham sido validadas. Os registros das execuções anteriores não foram disponibilizados pelo GitHub; não considere a compilação aprovada até uma execução terminar com sucesso. O fluxo também publica um artefato de diagnóstico mesmo quando falha.

### Controles touchscreen

- **Analógico inferior esquerdo:** movimentação.
- Inclinação leve do analógico: caminhada; inclinação maior: corrida.
- **PULAR:** executa o salto manual quando não houver travessia contextual automática.
- **CORRER:** ativa o sprint independentemente da inclinação do analógico.
- **CORRER:** aceleração gradual enquanto o botão estiver pressionado.
- **SLIDE:** deslizar sob obstáculos baixos ou conservar/ganhar embalo.
- **USAR:** aparece no conjunto de botões à direita; mire em um objeto interativo e toque para executar a ação.
- **Parkour automático:** Vault, Mantle, saltos de buracos, Wall Run e Rail Run são acionados pela leitura do ambiente; não exigem botão de ação.
- **Arrastar no lado direito:** controlar a câmera.
- **Tecla R (no computador):** voltar ao ponto inicial.
- O topo da tela mostra FPS e estado atual do personagem.

## Verificação do rig esquelético e das animações

O visual do personagem agora é construído em runtime por `SkeletalParkourRig`:
- `Skeleton3D` com hierarquia de pelve, coluna, peito, pescoço, cabeça, braços, antebraços, coxas, canelas e pés.
- Peças visuais leves em `MeshInstance3D`, ligadas aos ossos por `BoneAttachment3D`. Isso permite que as partes acompanhem a pose do esqueleto sem exigir uma malha externa com pesos de skinning.
- `AnimationPlayer` com clipes procedurais IDLE, WALK, RUN, SPRINT, SLIDE, JUMP, FALL, VAULT, MANTLE, WALL RUN, RAIL RUN, LANDING e BLOCKED.
- `AnimationTree` ativo, com `AnimationNodeStateMachine`, BlendSpace 1D de locomoção e BlendSpace 1D de salto/queda.
- O BlendSpace converte velocidades de 3,0 / 6,5 / 9,5 m/s nos pontos de WALK / RUN / SPRINT, respectivamente; isso mantém a corrida acessível na velocidade normal do controlador.
- IDLE usa respiração discreta de 3,2 s; WALK / RUN / SPRINT usam ciclos de 1,05 / 0,68 / 0,56 s, com contra-rotação da cabeça e trilhas de animação proporcionais ao ciclo.
- Joelhos com rotação local negativa em X, direcionando a canela para +Z (posterior) no personagem voltado para -Z; flexão limitada a 0–135 graus. WALK usa cerca de 24°, RUN cerca de 86° e SPRINT cerca de 100° no pico de balanço.
- Braço esquerdo recua quando a perna esquerda avança (e vice-versa); pelve e tórax têm contra-rotação discreta.
- As trilhas do `AnimationPlayer` apontam para `Skeleton3D:<osso>` (relativo à raiz padrão `..` do AnimationPlayer), pois o player e o esqueleto são nós irmãos; o teste automatizado confere o caminho e a existência de cada osso referenciado.
- Transições com suavização entre locomoção, ar, slide, vault, mantle, wall run, rail run e aterrissagem.
- Clipes de ação separados em cinco fases (preparação, impulso/contato, pose principal, recuperação e saída), com trilhas próprias para tronco, tórax, cabeça, braços, antebraços, ombros, coxas, joelhos e pelve.
- Interpolação cúbica nas ações de execução única para suavizar aceleração/desaceleração entre poses; ciclos e locomoção permanecem lineares para preservar desempenho.
- WALK/RUN/SPRINT elevam alternadamente o pé em balanço (0,08/0,14/0,16 m) e mantêm o pé oposto na fase de apoio.
- O tempo dos clipes Slide/Vault/Mantle/Landing é sincronizado com os respectivos estados de movimento: 0,85 s / 0,45 s / 0,621 s / 0,54 s nos valores padrão.
- BLOCKED segura a reação por 0,28 s e desacelera o personagem para que a pose de proteção seja visível.
- Fall, Wall Run e Rail Run são cíclicos; Slide, Jump, Vault, Mantle e Landing são de execução única. O teste de rig verifica os modos de loop, cinco chaves por trilha e poses centrais diferentes entre Slide, Vault e Mantle.
- Solvers `SkeletonIK3D` nas duas pernas. Os alvos dos pés são atualizados no `_physics_process`, e as consultas excluem o corpo do jogador. A influência do IK é suavizada: fica ativa apenas quando o personagem está apoiado e praticamente parado; durante WALK/RUN/SPRINT, salto, slide e travessias, cai para zero para não prender os pés nem sobrescrever a passada. As sondagens do piso também são suspensas quando o IK está desligado.
- A cadeia óssea foi dimensionada para alcançar o tornozelo sem exigir extensão impossível: a canela usa 0,48 m e o segmento do tornozelo/pé 0,34 m. O alvo fica cerca de 0,13 m acima do piso detectado, alinhando a sola da bota ao chão. Os pole vectors ficam atrás (+Z) e próximos à altura dos joelhos.
- O controlador de movimento existente continua responsável pela física e pela detecção contextual. O rig recebe o estado e a velocidade e apenas representa a ação visualmente.

### Testes automatizados adicionados

O teste `tests/parkour_sandbox_test.gd` também verifica:
- reconhecimento do obstáculo baixo como Vault;
- início do Vault após a verificação adaptativa de espaço da cápsula;
- reconhecimento da plataforma elevada como Mantle;
- início do Mantle sem atravessar a plataforma;
- classificação da passagem baixa como Slide, evitando tratá-la como parede escalável.

Essas verificações foram adicionadas como regressões, mas ainda dependem de uma execução real no Godot 4.4.1 para serem consideradas aprovadas.

O teste `tests/skeletal_parkour_rig_test.gd` verifica a criação do Skeleton3D, quantidade mínima de ossos, clipes essenciais, AnimationTree ativo, presença dos dois solvers IK e a transição da influência do IK: liberada durante RUN e reativada em IDLE. Execute com:

```bash
godot --headless --path . --script res://tests/skeletal_parkour_rig_test.gd
```

Esse teste também foi incluído no fluxo automático do GitHub Actions. Execute ainda os testes existentes de controles, movimentação e sandbox.

### Limites que ainda precisam de validação visual

- O personagem é modular e procedural, não uma malha única com skinning e pesos pintados. As peças são primitivas leves presas aos ossos.
- Os clipes são gerados por código e precisam de ajuste visual fino no editor e no aparelho.
- O IK depende de colisores no layer configurado em `foot_collision_mask`; ajuste esse valor se o piso usar outra camada.
- A execução do teste automatizado e a inspeção visual no Godot 4.4.1 ainda precisam ser realizadas antes de considerar a migração validada.
- A performance final no Moto G53 5G precisa ser medida no aparelho real.

Checklist:
- [ ] Confirmar no Godot que o Skeleton3D é construído sem erros.
- [ ] Conferir se os BoneAttachment3D acompanham os ossos.
- [ ] Verificar transições IDLE/WALK/RUN/SPRINT e confirmar que 6,5 m/s seleciona RUN e 9,5 m/s seleciona SPRINT.
- [ ] Observar os joelhos de frente e de lado: flexão deve apontar para trás, sem inversão ou hiperextensão.
- [ ] Confirmar contra-movimento entre braço e perna do mesmo lado durante WALK e RUN.
- [ ] Confirmar que Alt (PC) e a inclinação leve do analógico (Android) ativam WALK, enquanto a direção normal ativa RUN e Shift/CORRER ativa SPRINT.
- [ ] Confirmar que RUN tem cadência visivelmente mais rápida que WALK, sem deslize excessivo dos pés.
- [ ] Conferir inclinação frontal do tronco, balanço da pelve e oscilação vertical sem saltos abruptos.
- [ ] Verificar SLIDE, JUMP/FALL, VAULT, MANTLE, WALL RUN, RAIL RUN e LANDING; confirmar que cada movimento tem postura visual distinta.
- [ ] Confirmar que as animações de ação começam e terminam sem cortes, que as poses-chave desaceleram suavemente, e que FALL/WALL RUN/RAIL RUN repetem sem salto visível entre o último e o primeiro quadro.
- [ ] Observar se braços e pernas acompanham o sentido do movimento, sem cruzamentos exagerados nem inversão dos joelhos; durante Mantle, os dois braços devem alcançar a borda juntos e, durante Fall, os braços devem abrir para os lados.
- [ ] Verificar que WALK/RUN/SPRINT levantam o pé em balanço e alternam corretamente o apoio, sem arrastar os dois pés ao mesmo tempo.
- [ ] Confirmar que o IK dos pés não prende as pernas durante Slide, Jump, Vault, Mantle, Wall Run, Rail Run, Landing ou Blocked; os alvos fixos devem atuar somente em repouso.
- [ ] Confirmar que Slide, Vault, Mantle e Landing não são interrompidos antes de concluir suas animações.
- [ ] Tentar uma travessia sem espaço livre e confirmar que BLOCKED apresenta reação curta, sem deixar o personagem deslizar continuamente contra o obstáculo.
- [ ] Conferir se os alvos IK acompanham o piso em rampas e pequenas irregularidades.
- [ ] Confirmar que o IK assenta os pés em IDLE e libera as pernas durante WALK/RUN/SPRINT, sem travar os pés no mesmo ponto.
- [ ] Repetir curvas e mudanças rápidas de estado sem torção ou estalos.
- [ ] Testar por pelo menos 5 minutos no Moto G53 5G e observar FPS, travamentos e aquecimento.

## Roteiro curto de teste

1. No piso amplo, caminhe e segure **CORRER** para observar a aceleração gradual.
2. Aproxime-se do bloco baixo em movimento: o Vault deve iniciar automaticamente quando houver espaço e velocidade suficientes.
3. Continue em direção à plataforma azul: o Mantle deve iniciar automaticamente e terminar sobre a superfície.
4. Corra em direção à faixa de buracos/plataformas: o salto automático só deve ocorrer quando houver chão detectado do outro lado.
5. Corra próximo à parede roxa e mantenha **CORRER**; o Wall Run deve iniciar automaticamente com uma pequena impulsão quando houver parede lateral adequada e espaço para seguir.
6. Corra em direção ao trilho amarelo segurando **CORRER**: o Rail Run deve iniciar sem botão de ação.
7. Use **SLIDE** na passagem baixa e em piso aberto para verificar passagem e conservação do embalo.
8. Use **R** para voltar ao ponto inicial.

## Limites conhecidos desta entrega

- O personagem usa um rig procedural articulado de baixo custo; a cápsula continua sendo apenas a colisão física invisível.
- O sandbox é uma plataforma de teste elevada e temporária sobre o mundo procedural. Não é conteúdo final do mapa.
- A validação do GitHub Actions ainda precisa de diagnóstico: a execução mais recente falhou antes de registrar qualquer step do job (runner não provisionado/sem identificação), e os logs retornaram 404. Portanto, não há aprovação automatizada nem confirmação de execução local nesta entrega.
- A arena de teste mede 24 × 34 m e contém faixas para Vault, Mantle, Wall Run, Rail Run, Slide e saltos.
- Foram adicionados testes automatizados para estrutura da arena, movimentação básica, câmera, reset, articulações e animação. Eles ainda precisam ser executados em uma instalação funcional do Godot 4.4.1.
- O funcionamento final de Vault, Mantle, Wall Run, Rail Run, câmera e multitouch precisa ser confirmado no Godot e no aparelho real.


## Regressões adicionais de movimentação

- Obstáculo próximo: a sondagem do topo usa a distância real da primeira colisão, não uma distância fixa à frente.
- Salto de vão: só é aceito quando existe piso na chegada e a cápsula inteira tem espaço livre.
- Configuração: os limites de Vault/Mantle e a duração de travessia vêm do recurso PlayerMovementConfig; a altura inicial do arco considera a altura do obstáculo.
- Animação: Rail Run possui estado próprio, separado de Wall Run.
- Direção: a rotação do personagem usa velocidade de resposta configurável e inclinação visual sutil em curvas.

Esses cenários estão cobertos por testes de regressão, ainda pendentes de execução real no Godot 4.4.1.


## Desempenho de geração do terreno

- A malha de cada região pré-calcula uma grade compacta de alturas com uma borda adicional.
- Vértices e normais reutilizam essas amostras, preservando a função de altura original.
- O ganho real precisa ser medido no Godot e no Moto G53 5G; esta alteração reduz cálculos repetidos, mas não substitui profiling.

## Atualização do personagem e da travessia — dezembro de 2026

O objetivo visual foi simplificado: personagem humanoide funcional, não um modelo realista. O rig mantém volumes leves por segmentos articulados, com pelve, tronco, cabeça, ombros, braços, antebraços, mãos, coxas, canelas e pés. Foram removidos os volumes decorativos extras do último ajuste; permanecem apenas os ombros e mãos básicos necessários para uma silhueta legível. Isso reduz nós e geometria desnecessários para o Moto G53 5G.

A cápsula física continua independente da malha visual. O esqueleto continua responsável por WALK/RUN/SPRINT, salto, queda, slide, vault, mantle, wall run e rail run. A meta é que o personagem tenha articulações suficientes para testar alcance, apoio e transferência de peso, sem gastar desempenho com rosto detalhado, músculos ou materiais complexos.

Ao iniciar Vault ou Mantle, a orientação visual agora acompanha a direção horizontal real da aproximação. Como o detector recebe o vetor de movimento relativo à câmera e lança sondagens em torno dessa direção, a abordagem pode acontecer pela frente, por trás, pela esquerda, pela direita ou na diagonal — não deve depender de um único lado frontal fixo.

Foi acrescentado ao teste `tests/parkour_physics_test.gd` um cenário de regressão que posiciona uma caixa em cada uma das quatro direções cardinais e verifica se o detector classifica uma travessia Vault/Mantle em cada aproximação. O teste precisa passar no Godot 4.4.1 antes de considerar a interação validada.

**Limite atual:** as mãos já existem como volumes simples e a animação Mantle leva os braços à frente, mas ainda não há IK de mãos prendendo cada palma exatamente à borda detectada. Isso é uma etapa posterior de interação física/visual; não será simulada como concluída antes de ser implementada e testada.

A última execução do GitHub Actions falhou muito rapidamente, sem disponibilizar logs nem etapas do job. Não foi possível determinar se a falha veio do provisionamento do runner ou do projeto. O Godot não está instalado neste ambiente de execução, então a validação local também permanece pendente.


## Atualização de detecção 360° e sequência de parkour — dezembro de 2026

- A arena de testes foi ampliada de 24 x 34 m para 36 x 44 m.
- Foram distribuídos seis obstáculos adicionais, com alturas, rotações e orientações variadas, para exercitar aproximações de frente, por trás, pelos lados e na diagonal.
- O detector agora alcança até 2,8 m conforme a velocidade máxima configurada e usa cinco sondagens laterais em cada faixa de altura. A varredura continua limitada ao intervalo de detecção, em vez de executar continuamente a cada quadro.
- Quando o analógico fica neutro durante o embalo, a direção de detecção passa a usar a velocidade horizontal real do personagem.
- Em velocidade de sprint, o intervalo entre sondagens automáticas é reduzido. A detecção também é tentada antes da recuperação de aterrissagem, para permitir encadear um novo obstáculo logo após pousar.
- Essas mudanças foram gravadas na branch, mas ainda precisam passar pelo Godot 4.4.1 e por testes no aparelho. Não considerar a interação 360° ou a sequência de obstáculos aprovada até a validação automatizada e manual.

### Teste manual adicional

1. Aborde cada obstáculo novo por frente, trás, esquerda, direita e diagonais.
2. Repita a aproximação em caminhada, corrida e sprint.
3. Salte ou atravesse um obstáculo e mantenha o movimento em direção ao próximo. Verifique se a detecção acontece logo após aterrissar, sem precisar parar ou apertar outro botão.
4. Faça curvas rápidas antes do segundo obstáculo e confirme que o personagem continua detectando com base no embalo.
5. Observe se o detector não inicia uma travessia quando a cápsula não tem espaço livre ou quando o obstáculo está acima do limite configurado.


## Subida com apoio das mãos — dezembro de 2026

- O Mantle deixou de usar uma única curva parabólica para todo o movimento.
- A subida agora tem três fases: aproximação da borda, puxada vertical com apoio das mãos e transferência do corpo para o topo.
- O detector fornece o ponto de contato da borda e a direção da face abordada.
- O rig ganhou ossos de mão e dois solvers de IK (cinemática inversa), com alvos mantidos no ponto de contato durante a puxada.
- O caminho da cápsula é validado em três segmentos antes de iniciar a subida. Se algum segmento estiver bloqueado, a tentativa é cancelada e o apoio das mãos é desativado.
- A margem de aterrissagem foi reduzida para evitar que o personagem termine visivelmente suspenso acima da superfície.
- A detecção automática agora pode ser tentada durante a recuperação de aterrissagem, desde que a velocidade e a distância sejam suficientes.

A validação do Godot ainda é necessária. Os workflows anteriores falharam antes de expor etapas ou logs úteis; a execução local também não está disponível neste ambiente. Não marcar a mecânica como aprovada até o teste headless e o teste no jogo confirmarem o resultado.


- Durante um salto, o personagem também pode marcar uma travessia à frente. Ao aterrissar, a detecção é refeita com a posição atual, evitando usar um alvo antigo.
- A influência do IK das mãos agora entra e sai gradualmente, evitando que os braços sejam puxados instantaneamente para a borda.


### Ajuste da área de aterrissagem e regressões de direção

- Em Mantle, o detector tenta encontrar uma área de aterrissagem sobre o próprio objeto. Isso mantém o personagem no topo de plataformas largas em vez de enviá-lo automaticamente para o chão depois delas.
- Se a caixa for estreita demais para acomodar a cápsula do personagem, o detector procura uma área segura depois dela.
- Os testes de detecção agora cobrem oito aproximações: quatro direções cardinais e quatro diagonais.
- O teste físico remove a parede usada na etapa anterior antes de iniciar a bateria direcional, evitando que uma colisão antiga contamine os resultados.
- O teste de Mantle verifica o destino sobre a plataforma, a progressão gradual, o apoio das duas mãos e a chegada ao topo.

### Estado da validação automatizada

As execuções recentes do workflow de validação e da exportação Android continuam terminando antes de disponibilizar etapas, logs ou artefatos. Foram feitas novas tentativas de execução; o GitHub retornou novamente jobs encerrados como falha com logs_url vazio e sem etapas. Isso impede identificar uma falha de código a partir desses resultados. O projeto ainda precisa de uma execução real no Godot 4.4.1 para confirmar a compilação e a física.


## Nova direção de jogo — primeira pessoa e interação híbrida

Esta seção substitui as instruções anteriores de câmera em terceira pessoa e controles com botão de corrida.

### Câmera e desempenho

- A câmera fica diretamente no pivô da cabeça/olhos do jogador, sem `SpringArm3D`.
- O rig esquelético de terceira pessoa não é instanciado na cena principal. A cápsula de colisão e o controlador continuam ativos.
- O movimento da câmera representa a locomoção: balanço leve ao andar/correr, descida durante Slide, resposta ao salto/queda e pequeno impacto ao aterrissar.
- Dois braços de baixo custo (cápsulas e esferas simples) ficam presos à câmera e fazem movimentos curtos de corrida, elevação no pulo, recolhimento no Slide e alcance durante Vault/Mantle.
- O campo de visão aumenta suavemente conforme a velocidade. Efeitos de linhas nas bordas da tela aparecem apenas quando a velocidade é alta.
- O efeito de velocidade é desenhado no HUD em baixa frequência de atualização, evitando criar partículas por quadro.

### Controles atuais

| Ação | Android | Computador |
|---|---|---|
| Movimentar | Analógico virtual esquerdo | W A S D |
| Olhar | Arrastar no lado direito | Mouse |
| Pular | Botão PULAR | Espaço |
| Deslizar | Botão SLIDE | Ctrl |
| Interagir | Botão USAR | E |
| Voltar ao início da arena | — | R |

Não existe botão de correr. A velocidade aumenta conforme a inclinação do analógico ou a intensidade do movimento. No teclado, manter uma direção de movimento produz corrida automaticamente.

### Reconhecimento híbrido dos objetos

O detector combina leitura física do cenário (raios, altura, superfície superior e espaço livre para a cápsula) com perfis opcionais definidos nos próprios objetos. Objetos sem perfil continuam usando a classificação geométrica automática.

Para marcar um objeto no editor do Godot, selecione o nó físico que recebe a colisão ou um dos seus nós-pai e adicione um dos grupos abaixo:

| Grupo | Comportamento |
|---|---|
| `parkour_climbable` | Prioriza escalada/Mantle. |
| `parkour_mantle` | Força a classificação como superfície de subida, respeitando a altura máxima configurada. |
| `parkour_vaultable` | Permite Vault somente dentro do limite de altura do Vault. |
| `parkour_slide` | Identifica uma passagem baixa para Slide. |
| `parkour_blocked` | Impede travessia automática naquele objeto. |

Também é possível definir o metadado `parkour_type` com um dos valores `climbable`, `mantle`, `vaultable`, `slide` ou `blocked`. O perfil pode ficar no nó de colisão ou em um dos seus cinco níveis de pais.

Para exibir um nome específico quando o jogador mirar no objeto, adicione o metadado `interaction_name`, por exemplo `"Parede escalável"`. Sem esse metadado, o HUD apresenta um rótulo genérico baseado no perfil reconhecido.

### O que validar no aparelho

1. Confirme que a câmera está na altura dos olhos e não mostra o corpo do personagem.
2. Olhe para diferentes objetos e confira se o rótulo de interação aparece apenas quando a mira aponta para eles.
3. Teste objetos sem grupo (classificação automática) e objetos com cada perfil explícito.
4. Tente escalar superfícies marcadas como `parkour_climbable`, atravessar objetos baixos com Vault e passar sob objetos `parkour_slide`.
5. Faça aproximações de frente, trás, laterais e diagonais.
6. Use PULAR, aterrisse e continue em direção a outro obstáculo para verificar o encadeamento.
7. Compare o FOV e os efeitos de velocidade em movimento lento e rápido.
8. Teste por pelo menos cinco minutos no Moto G53 5G, observando FPS, travamentos e aquecimento.

### Testes automatizados desta mudança

- `tests/mobile_controls_test.gd`: confirma os botões PULAR, SLIDE, CORRER e USAR, sem RESET na interface.
- `tests/first_person_interaction_test.gd`: verifica câmera direta, ausência de SpringArm e rig de terceira pessoa, altura da câmera, componente de interação e objetos demonstrativos.
- `tests/parkour_sandbox_test.gd`: agora valida a câmera em primeira pessoa e os dois botões atuais, mantendo os cenários de parkour.

**Estado da validação:** os testes foram atualizados e adicionados ao GitHub Actions, mas ainda precisam ser executados com Godot 4.4.1. Não considerar a versão aprovada nem o desempenho confirmado no Moto G53 5G antes de uma execução bem-sucedida e de teste no aparelho.


## Revisão visual de primeira pessoa — mãos, pernas e alcance de interação

- Confirmar que as mãos exibem palma, quatro dedos e polegar, sem aparência de esfera.
- Conferir se braços e mãos permanecem dentro da área visível em telas móveis com proporções diferentes.
- Durante Jump, Fall, Vault e Mantle, confirmar que as duas pernas e os calçados aparecem na parte inferior da câmera e acompanham a flexão dos joelhos.
- Confirmar que as pernas desaparecem em Idle/Walk/Run para não ocupar a tela continuamente.
- Conferir a nova área de expansão do viewport e o aumento proporcional dos controles touchscreen.
- Repetir a aproximação de obstáculos andando para frente, para trás, para a esquerda, para a direita e em diagonais. A detecção deve usar o vetor real de movimento, não a direção fixa da câmera.
- Repetir Vault/Mantle com aproximações pelas quatro laterais e verificar que a orientação acompanha a face abordada.
- Medir FPS e verificar ausência de queda perceptível no Moto G53 5G. O modelo de primeira pessoa usa poucas malhas simples e não projeta sombras.


## Percurso cronometrado e sistema de fluxo

1. Inicie na posição padrão e atravesse o portal azul para começar a tentativa.
2. Encadeie Vault, Mantle, Wall Run, Rail Run, Slide e saltos. Confira o aumento da pontuação e do multiplicador.
3. Faça aterrissagens após ações aéreas para receber o bônus de aterrissagem limpa.
4. Atravesse o portal verde no fim da arena e confira o tempo final.
5. Pressione R no PC para reiniciar a posição, a pontuação, o combo e o cronômetro.
6. Confirme que movimentos realizados antes do portal inicial não geram pontos e que o placar para de mudar após o portal final.


## Wall Jump, câmera e saída do Slide

- Durante Wall Run, pressionar PULAR deve impulsionar o jogador para longe da parede e para cima.
- Conferir que a câmera inclina suavemente para o lado da parede e retorna ao centro ao sair do estado.
- Conferir aumento moderado de FOV durante Wall Run, Rail Run, Vault e Mantle.
- Durante Slide, pressionar PULAR só deve iniciar o salto quando houver altura livre para restaurar a cápsula normal; não permitir salto com a cápsula presa sob um teto baixo.

## Interação com objetos — teste manual

A arena agora inclui quatro objetos de demonstração e um sistema reutilizável de interação em primeira pessoa.

1. Localize o **Painel de energia** na lateral esquerda da arena. Mire diretamente nele até aparecer o prompt contextual; pressione **E** no PC ou **USAR** no Android. O painel deve alternar entre ligado e desligado.
2. Localize a **Porta de teste**. Interaja uma vez para abrir e novamente para fechar. A rotação deve ser suave, sem teletransporte.
3. Localize a **Caixa transportável**. Use USAR para pegá-la; ela deve acompanhar a câmera sem bloquear o jogador. Pressione USAR novamente para soltá-la. A colisão deve ser restaurada e o prompt deve continuar disponível enquanto a caixa estiver sendo carregada.
4. Localize o **Terminal de ativação**. Ele aceita uma ativação; interações seguintes devem ser recusadas.
5. Coloque-se atrás de uma parede ou obstáculo e mire no objeto. A linha de visão deve ser bloqueada: não pode aparecer prompt nem ser possível interagir através da parede.
6. Afaste-se além do alcance configurado (3,2 m por padrão). O prompt deve desaparecer.
7. Mire em superfícies de parkour que não sejam interativas. Elas não devem receber o comando USAR.
8. Repita as interações enquanto anda, salta e aterrissa. O alvo deve acompanhar a mira e a detecção não deve interromper o controlador de movimento.

### Critérios de aceitação

- O raio sai da câmera e seleciona apenas o primeiro objeto atingido dentro do alcance.
- Objetos atrás de paredes ou fora do alcance não podem ser selecionados.
- A interface mostra o nome e a ação do objeto atual.
- O teclado usa E e o Android usa o botão USAR.
- toggle alterna estado; open abre/fecha com animação; activate aceita apenas a primeira ativação; pickup permite pegar/soltar e restaura as camadas de colisão.
- O componente de interação é independente do controlador de parkour e pode ser reutilizado em objetos novos.
- A bateria automatizada tests/world_interactable_test.gd deve passar no Godot 4.4.1 antes de considerar o sistema validado.

**Limite de validação:** o ambiente desta sessão não possui o executável Godot instalado. O código foi enviado ao GitHub, mas não declaro parsing, testes headless, exportação APK ou comportamento no Moto G53 5G como aprovados até os workflows concluírem com sucesso e o APK ser testado no aparelho.