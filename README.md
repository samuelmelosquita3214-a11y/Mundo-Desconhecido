# Mundo Desconhecido

Projeto de exploração e parkour 3D em Godot 4. A etapa atual usa uma arena temporária compacta para validar movimentação, câmera, colisões e controles antes de ampliar o mundo.

## Arena temporária de mecânicas

- Área jogável aproximada: **24 × 34 metros (816 m²)**.
- Piso único e limites físicos baixos para manter o teste concentrado.
- Pista central: Vault, Mantle, Wall Run e Rail Run.
- Faixa lateral esquerda: passagem baixa para testar Slide.
- Faixa lateral direita: plataformas em alturas diferentes para testar salto, aterrissagem e controle aéreo.
- Geometria simples com colisões estáticas e renderizador Compatibility.
- O gerenciador e os scripts do mundo procedural continuam no projeto, mas não são instanciados na cena principal de teste. Isso evita carregar terreno, vegetação e streaming durante a avaliação das mecânicas.

## Personagem e animação provisória

- A cápsula continua sendo a colisão física do CharacterBody3D.
- O visual é um rig procedural articulado de baixo custo, construído com cápsulas, esferas e caixas.
- Braços e pernas alternam em oposição durante corrida e sprint.
- Joelhos e cotovelos flexionam de forma contínua.
- Pelve e tronco aplicam contrarotações suaves durante mudanças de direção.
- O quadril recebe bobbing vertical sutil em movimento.
- Estados de salto, queda, slide, Vault, Mantle, Wall Run, Rail Run e aterrissagem ajustam a pose.
- A rotação visual suavizada do personagem alimenta a inércia de curva; nenhuma dessas animações altera a cápsula de colisão.

## Controlador de movimentação

- Controlador baseado em CharacterBody3D, com estados explícitos: Idle, Run, Sprint, Jump, CoyoteJump, Fall, Slide, Vault, WallRun, Mantle, Landing, Blocked e RailRun.
- Coyote Time, Jump Buffer, salto variável, aceleração no chão e controle aéreo.
- Slide com cápsula de colisão reduzida.
- Vault e Mantle com trajetória quadrática e verificação de espaço livre.
- Wall Run e Rail Run em implementação inicial, ainda sujeitos a teste prático.
- Controles touchscreen multitouch: analógico virtual, pulo, corrida, slide e ação contextual; arrasto no lado direito controla a câmera.
- Controles PC: WASD, Espaço, Shift, Ctrl, E, mouse e R para reset.
- Renderizador Compatibility e física a 60 Hz.

## Expansão futura do mundo

Os sistemas de mundo procedural permanecem separados e podem ser reativados quando a fase de mecânicas estiver estável. A escala planejada anterior é de regiões de 64 × 64 m, com streaming por proximidade e terreno determinístico. A arena temporária não substitui nem apaga esses sistemas; apenas mantém a cena principal leve durante os testes.

## Validação

- Testes existentes: testes de região, física de parkour, controles mobile e consistência de framerate.
- Novos testes: tests/stylized_rig_test.gd (articulações, contrabalanço, oposição dos membros e bobbing) e tests/parkour_sandbox_test.gd (dimensões da arena, obstáculos, movimento básico, câmera, reset e controles touchscreen).
- O projeto deve ser importado e executado no Godot 4.4.1 para validar parsing, poses, colisões e câmera.
- O ambiente desta execução não possui Godot instalado. Portanto, as alterações de código ainda não foram compiladas nem executadas aqui; a confirmação final depende do Godot 4.4.1 e de teste no Moto G53 5G.

## Roteiro rápido de teste

1. Caminhe, corra e faça curvas em torno da arena.
2. Teste salto normal, salto variável e coyote time.
3. Use Slide na faixa lateral esquerda.
4. Use Vault no bloco baixo da pista central.
5. Use Mantle na plataforma azul.
6. Salte ao lado da parede roxa e mantenha Sprint para testar Wall Run.
7. Alcance o trilho amarelo e use a ação contextual para Rail Run.
8. Use R ou RESET para voltar ao início.
