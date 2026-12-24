# Ravyria: tarefas do OTClient

Lista do que já foi feito e do que falta fazer no client. O servidor tem a própria lista, no arquivo de mesmo nome do repositório `canary`.

Última atualização: 24/12/2026

## Como usar

- Todo commit que muda o client atualiza este arquivo no mesmo commit.
- Tarefa pronta: marque com `[x]`, mova para **Feito** e escreva a data. O commit aparece no histórico do arquivo; os antigos estão com o código.
- Problema novo: entra em **A fazer**, na prioridade certa.
- **Feito** quer dizer que está na `main`. Se ainda falta conferir no jogo, a tarefa também aparece em **Falta testar no jogo**.

## A fazer

### Prioridade média

- [ ] Esc na busca do Boss Cooldowns chama um método que não existe (`modules/game_analyser/classes/BossCooldown.lua:73`)
- [ ] Loot Analyser chama `getPriceValue`, que não existe, quando o item chega sem preço (`modules/game_analyser/classes/LootAnalyser.lua:147`)
- [ ] Action bar: se salvar falhar, o tratamento do erro também quebra (`modules/game_actionbar/logics/ApiJson.lua:526, 530`)
- [ ] O log de erros é apagado toda vez que o client abre
- [ ] Rodar as suítes de `tests/lua` no CI, que hoje só compila e confere a sintaxe

### Prioridade baixa

- [ ] Três nomes não cabem na lista de Hotkeys
- [ ] Limpar chamadas quebradas em código que nada usa (`keybins.lua:777, 798`, `options.lua:1815`, `util.lua:40`)
- [ ] Task Board: mostrar o segundo item das ofertas duplas (`src/client/protocolgameparse.cpp:4884`)
- [ ] Notícias do jogo: o client recebe e ignora (`src/client/protocolgameparse.cpp:5258`)
- [ ] Traduções: faltam 3 textos em português e cerca de 2.500 em cada um: espanhol, alemão, polonês e sueco

### Suspeitas para conferir

Apareceram em uma cópia de teste e podem não ser defeito.

- [ ] A janela Skills volta com altura menor que a escolhida
- [ ] A seta das abas do chat continua visível depois que todas as abas cabem
- [ ] O slot do container não fica marcado ao arrastar um item por cima
- [ ] O título da janela Unjustified Points fica em inglês com o client em português
- [ ] As opções de escala mostram números como "1.0419334173203x"
- [ ] As capturas com quadros anteriores salvam 2 imagens em vez de 4
- [ ] A página do Quest Log no Compendium mostra o texto em uma coluna estreita
- [ ] O rótulo do Spell List usa uma fonte diferente da esperada pelo teste
- [ ] As subáreas e doações do mapa da Cyclopedia falharam nos testes sem os arquivos de mapa

## Para o futuro

Decidido em 24/12/2026: fica para bem mais tarde. Ninguém deve começar sem o pedido do Lucas.

- [ ] Sons oficiais do 15.40, com o jogo inteiro sonorizado. Hoje falta a pasta `data/sounds/1540`, e o client funciona sem ela

## Falta testar no jogo

- [ ] Trocar de perfil nas opções com o personagem online e ver se o bot acompanha
- [ ] Baixar a última versão da `main` quando a lista terminar, com executável e módulos juntos
- [ ] Botão XP Boost da barra de status: clicar e ver se a oferta abre
- [ ] Atalhos personalizados: usar um de magia e um de texto, com o chat ligado e desligado
- [ ] Weapon Proficiency: escolher um perk e clicar em Apply
- [ ] Exercise weapons nos dummies

## Feito

### 24/12/2026

- [x] Trocar de perfil com o personagem online salva o perfil do personagem e atualiza o bot
- [x] Weapon Proficiency: se o Apply falhar, as escolhas pendentes são limpas e o erro vai para o log
- [x] Botão XP Boost da barra de status abre a oferta na Store
- [x] Atalhos personalizados: "Assign Spell" e "Assign Text" voltam a funcionar
- [x] Weapon Proficiency: um perk não escolhido volta a aceitar o clique (`8ce749c6`)
- [x] Chat: o menu abre quando há texto selecionado (`f38b7086`)
- [x] Novidades do repositório original trazidas para a nossa `main` (`05bbc25`)

### 23/12/2026

- [x] Exercise weapons: o client mira no dummy, e não na borda do chão (`007e50d`)
- [x] Trade do NPC: a seta anda um item por clique (`8193551`)
- [x] Trade do NPC: a lista mantém só as linhas visíveis (`0659a37`)
- [x] Reward Chest abre com o botão direito (`f61d02d`)
- [x] Action bar: a borda das posturas ativas acende (`0df2dc5`) e continua acesa ao voltar com o personagem online (`f93fdf0`)
- [x] Action bar: runa em multi-action não dá mais erro (`0fe8105`)
- [x] Sem aviso no log quando o client não tem os arquivos de som (`0c1e7e0`)
- [x] Nome de quem fala nas falas em fila e notícias vazias do Compendium (`8edd373`)
- [x] Wheel: as gemas dos Revelation Perks acendem (`f288a36`)
- [x] Lista de magias com fonte menor (`a52a3ed`)
- [x] Player Guide: botões com a fonte padrão (`c619a2c`)
- [x] Hunt Finder retirado do client (`610d445`)

### 22/12/2026

- [x] Serviços e login apontam para ravyria.com.br (`ee48a34`), com o login na porta 443 (`90c3059`)
