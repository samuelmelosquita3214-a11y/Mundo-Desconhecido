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
- **CORRER:** ativa o sprint independentemente da inclinação do analógico.
- **CORRER:** aceleração gradual enquanto o botão estiver pressionado.
- **SLIDE:** deslizar sob obstáculos baixos ou conservar/ganhar embalo.
- **USAR:** aparece na área inferior direita; mire em um objeto interativo e toque para interagir.
- **RESET:** retornar imediatamente ao ponto inicial da área de teste.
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

## Teste de interação com objetos

1. Na arena, localize o **Painel de energia**, a **Porta de teste** e o **Terminal de ativação**.
2. Aponte a mira para o painel dentro do alcance; o prompt contextual deve aparecer.
3. Pressione **E** no PC ou **USAR** no Android. O painel deve alternar o estado a cada interação.
4. Mire na porta e interaja duas vezes. Ela deve abrir e depois fechar com movimento suave.
5. Mire no terminal e interaja. A ativação deve ocorrer uma única vez.
6. Coloque uma parede entre a câmera e um objeto: o prompt deve desaparecer e a interação não deve alcançar o objeto atrás da parede.
7. Repita andando, saltando e após aterrissar; a seleção deve acompanhar a direção da câmera sem travar o parkour.

**Critérios:** alcance máximo de 3,2 m por padrão, linha de visão obrigatória, botão contextual somente atua no alvo atual e objetos não interativos não recebem comandos.
