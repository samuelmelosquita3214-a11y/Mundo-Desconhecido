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
| Olhar ao redor | Mouse |
| Correr | Shift |
| Slide | Ctrl |
| Voltar ao ponto inicial | R |

## Executar no Android / Moto G53 5G

1. Abra o projeto no Godot 4.4.1 e confirme **Compatibility** em Projeto → Configurações do Projeto → Renderização → Método.
2. Instale os **Export Templates** correspondentes ao Godot 4.4.1.
3. Configure o Android SDK/JDK em Editor → Configurações do Editor → Exportação → Android.
4. Em Projeto → Exportar, crie ou selecione um preset **Android**. Para o primeiro teste, use build de depuração.
5. Exporte o APK, transfira-o para o Moto G53 5G e instale-o. Se o Android solicitar, autorize a instalação para o aplicativo usado para abrir o APK.
6. Abra o jogo na orientação paisagem e teste os controles abaixo.

> Este repositório ainda não contém um APK exportado nesta entrega. A exportação precisa ser feita em uma instalação do Godot 4.4.1 com os templates e o SDK Android configurados.

### Controles touchscreen

- **Analógico inferior esquerdo:** movimentação.
- **CORRER:** aceleração gradual enquanto o botão estiver pressionado.
- **SLIDE:** deslizar sob obstáculos baixos ou conservar/ganhar embalo.
- **RESET:** retornar imediatamente ao ponto inicial da área de teste.
- **Parkour automático:** Vault, Mantle, saltos de buracos, Wall Run e Rail Run são acionados pela leitura do ambiente; não exigem botão de ação.
- **Arrastar no lado direito:** controlar a câmera.
- **Tecla R (no computador):** voltar ao ponto inicial.
- O topo da tela mostra FPS e estado atual do personagem.

## Verificação do rig e das poses

O personagem desta versão usa pivôs `Node3D` procedurais, não um `Skeleton3D` com `SkeletonIK3D` ou `AnimationTree`. A correção de joelhos é aplicada diretamente no pivô da articulação:

- Frente do personagem: eixo local `-Z`.
- Flexão dos joelhos: rotação positiva em `X`, que leva a canela para a frente (`-Z`), limitada a 135 graus.
- Mudanças de pose: interpolação de quaternions com `slerp()`; deslocamento vertical do quadril suavizado com `lerp()`.
- Corrida: ciclo de passada com fases de apoio e balanço; os pés avançam durante o balanço e permanecem baixos durante o apoio.
- Coordenação corporal: braços alternam em oposição às pernas; pelve e tronco fazem contrarrotação moderada; a cabeça compensa parte da inclinação do tronco.
- Articulações: joelhos mantêm flexão mínima de 5° e limite máximo de 135°, sempre no eixo local X positivo do rig atual.
- Pés: cada pé possui pivô próprio para elevação e ajuste de ponta durante o balanço.
- Slide: pose assimétrica controlada, com uma perna mais estendida e outra recolhida; a mudança de estado é amortecida pela interpolação.
- Salto/queda: a passada deixa de avançar no ar; as pernas e os braços usam poses específicas para cada estado.
- Aterrissagem: o quadril abaixa, os joelhos flexionam e o tronco acompanha a absorção visual do impacto.
- Limite atual: o rig ainda é procedural e estilizado. O apoio do pé é aproximado por fase local, não é um sistema completo de IK com travamento do pé no mundo.

Checklist adicional:
- [ ] IDLE: joelhos mantêm microflexão e a cabeça permanece relativamente estável.
- [ ] RUN em linha reta: joelhos dobram para a frente, pés alternam apoio/balanço e braços se movem em oposição às pernas.
- [ ] RUN em curva fechada para os dois lados: sem inversão de joelho nem torção visual brusca do quadril.
- [ ] RUN -> SLIDE -> RUN repetidamente: sem snap de pose, pés atravessando o piso ou tronco esticando.
- [ ] SLIDE sob a passagem baixa: cápsula reduzida passa sem perder contato com o chão; ao sair, a cápsula só volta à altura normal quando houver espaço livre.
- [ ] VAULT e MANTLE: pés terminam sobre a superfície, sem afundar ou permanecer suspensos.
- [ ] JUMP -> FALL -> LANDING: flexão dos joelhos permanece no sentido correto, os pés não continuam uma passada de corrida no ar e a aterrissagem absorve o impacto visualmente.
- [ ] Android/Moto G53 5G: testar por pelo menos 5 minutos, observar FPS no overlay e procurar quedas persistentes, travamentos ou aquecimento anormal.

## Estado da migração para AnimationTree e IK

A migração solicitada para `AnimationTree` + `AnimationNodeStateMachine`, BlendSpaces e IK esquelético não pode ser considerada concluída nesta revisão. A cena atual gera o personagem por primitivas `MeshInstance3D` parentadas em pivôs `Node3D`; não há malha com skinning, hierarquia de ossos importada nem clipes de animação para alimentar os BlendSpaces. Criar um `AnimationTree` vazio ou nós IK sem uma malha vinculada produziria uma implementação apenas nominal, sem animação ou correção biomecânica visível. Para concluir essa etapa corretamente, a cena precisa receber um personagem com `Skeleton3D` e animações compatíveis (Idle, Walk, Run, Sprint, Slide, Jump/Fall, Vault, Mantle e WallRun). A automação contextual já existente permanece independente e não deve ser substituída por animações.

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
