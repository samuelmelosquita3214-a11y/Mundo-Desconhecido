# Mundo Desconhecido

Projeto de exploração 3D em Godot 4, com mundo procedural expansível e foco em compatibilidade móvel.

## Escala e mundo
- Regiões de 64 × 64 metros.
- Área inicial planejada: 64 × 64 regiões (4.096 × 4.096 metros; 16,78 km²).
- Geração procedural determinística por coordenadas e carregamento progressivo.
- Terrenos de pradaria, floresta, terras secas e áreas elevadas.
- Rios, lagos, colinas, montanhas, pedras, ruínas e vegetação agrupada com MultiMesh.
- Pontos de interesse com descoberta durante a sessão.

## Personagem e movimentação
- Controlador CharacterBody3D com movimento, gravidade, salto e câmera em terceira pessoa.
- Modelo modular procedural em `scenes/player/articulated_character.tscn`.
- Hierarquia de pivôs independentes: pescoço, cabeça, ombros, cotovelos, pulsos, quadris, joelhos e tornozelos.
- Segmentos visuais separados para braços, antebraços, mãos, coxas, canelas e pés.
- Dedos simplificados opcionais para manter o custo geométrico baixo.
- Estados de movimento: repouso, caminhada, corrida, subida do salto, queda e aterrissagem.
- Ritmo das passadas acompanha a velocidade real do personagem; tronco e pelve compensam deslocamentos laterais.
- Transições procedurais suavizadas e sincronizadas com a física.
- Salto com tolerância de borda (coyote time), fila curta de comando (jump buffer) e altura variável conforme o tempo de pressão.
- Aceleração e desaceleração separadas para solo e ar, com controle aéreo ajustável.
- O modelo visual é independente da cápsula de colisão, evitando colisões instáveis causadas pelas peças móveis.

## Desempenho e renderização
- Renderizador Compatibility para ampla compatibilidade com dispositivos móveis.
- Malhas primitivas reutilizam materiais por personagem.
- Sem física individual nas peças visuais; apenas a cápsula principal participa da colisão.
- Evitar criação de nós e malhas durante o processamento por quadro.

## Controles provisórios para computador
- WASD: movimentar.
- Espaço: pular (soltar cedo reduz a altura do salto).
- Shift: correr.
- No Android, controles de toque aparecem na tela; arrastar o lado direito ajusta a câmera.
- O teclado é o esquema provisório para testes no computador.
- Mouse: girar a câmera.
- Esc: liberar o mouse.

## Validação
O workflow do GitHub Actions importa o projeto no Godot 4.4.1, executa o teste de fumaça das regiões e inicia a cena principal em modo headless. A execução visual e a avaliação de FPS ainda precisam ser verificadas no editor Godot e no Moto G53 5G.

## Escopo
A prioridade continua sendo o mundo explorável, sua estrutura e o desempenho. O rig usa animação procedural estilizada e ainda precisa de avaliação visual e de desempenho em um aparelho real.
