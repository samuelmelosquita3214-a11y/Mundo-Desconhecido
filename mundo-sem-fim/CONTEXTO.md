# Contexto da conversa (31/12/2026)

Resumo do que foi conversado com o Claude. Não é a transcrição completa.

## Arquivos
- `index.html`: jogo **Mundo Sem Fim** (versão mais recente)
- `limpa-tudo.html`: jogo **Limpa Tudo**
- `.gdignore`: faz o Godot ignorar esta pasta

São páginas HTML, separadas do projeto Godot do repositório. Basta abrir no navegador.
O Mundo Sem Fim precisa de internet (carrega o three.js r128 do cdnjs).

## O que foi conversado
1. Dá pra criar uma rede neural? Sim. Ideias: XOR, dígitos, fotos, jogos.
2. Interpretar um ambiente e transformar em 3D: detecção de objetos (YOLO),
   profundidade (Depth Anything), fotogrametria e Gaussian Splatting.
3. Apps grátis de celular pra escanear: Scaniverse, RealityScan, KIRI Engine
   (também: SkyeBrowse, Polycam, MagiScan).
4. Jogo satisfatório: foi escolhido "limpar sujeira", que virou o Limpa Tudo.
5. Mundo grande para explorar, que virou o Mundo Sem Fim.

## Mundo Sem Fim: pedidos atendidos
- Mundo 3D gerado enquanto se anda (florestas, montanhas, lagos, vilas)
- Torres com escada e asa-delta triangular com rastros coloridos
- Gráficos: sombras, céu, nuvens, água com ondas, flores, animais
- Animação do boneco com joelhos e cotovelos
- Menu com recorde (o recorde não aparece durante o jogo)
- Pontos: cristal 100, voo 1 por metro, segredo 500
- Tela deitada
- 4 segredos com memes, um com passagem secreta
- Botões móveis e com tamanho ajustável, botão de visão e zoom com dois dedos

## Testes
No computador: subida da torre, asa-delta, ajuste dos botões e passagem secreta.
Falta testar no celular, principalmente o zoom com dois dedos e o desempenho.
O Limpa Tudo não foi testado rodando.

## Atualização de desempenho e parkour (31/12/2026)
- O jogo agora fica em `index.html` (o ZIP foi descompactado)
- Gráficos leves por padrão, 3 missões salvas, percursos com estrela, escalada e pulo na parede
- Testado só em navegador no computador; falta testar no celular

## Jogar junto (31/12/2026)
- Sala com código de 5 caracteres (PeerJS, direto entre aparelhos, até 8 jogadores)
- Cada um vê os outros; itens, pontos e missões são individuais

## Loja e movimento (31/12/2026)
- Um objetivo por vez, moedas e diamantes, loja com melhorias e visuais
- Paraquedas automático em queda alta; asa-delta só pelo botão
- Corrida na parede, escalada animada, rolamento, salto longo; menos itens no mapa

## Combate e noite (31/12/2026)
- Botão BATER, criaturas, vida, altar com ondas, PvP opcional (desligado por padrão)
- Dia de 5 min e noite de 3 min, sustos (dá para desligar), música sombria
- Casa assombrada, cemitério, forte, altar e mais 8 segredos (16 no total)

## Ideias sugeridas, ainda não feitas
- Mundo Sem Fim: moradores com missões, veículos, dia e noite
- Limpa Tudo: mangueira de água, mais fases, moedas e esponjas
