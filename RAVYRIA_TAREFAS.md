# Ravyria: tarefas do OTClient

Lista do que já foi feito e do que falta fazer no client. O servidor tem a própria lista, no arquivo de mesmo nome do repositório `canary`.

Última atualização: 28/12/2026

## Como usar

- Todo commit que muda o client atualiza este arquivo no mesmo commit.
- Tarefa pronta: marque com `[x]`, mova para **Feito** e escreva a data. O commit aparece no histórico do arquivo; os antigos estão com o código.
- Problema novo: entra em **A fazer**, na prioridade certa.
- **Feito** quer dizer que está na `main`. Se ainda falta conferir no jogo, a tarefa também aparece em **Falta testar no jogo**.

## A fazer

### Prioridade média

- [ ] Teleports: antes de abrir o servidor, religar o level mínimo (`REQUIRE_LEVEL` no `teleports.lua` e no `hunt_teleports.lua` do servidor)

### Prioridade baixa

- [ ] Traduções, terceira parte: em espanhol, alemão, sueco e polonês faltam cerca de 280 explicações longas do client (dicas e avisos) e 590 textos que vêm do servidor (descrições da Store e avisos de eventos). Até lá, eles aparecem em inglês

## Para o futuro

Decidido em 24/12/2026: fica para bem mais tarde. Ninguém deve começar sem o pedido do Lucas.

- [ ] Sons oficiais do 15.40, com o jogo inteiro sonorizado. Hoje falta a pasta `data/sounds/1540`, e o client funciona sem ela

## Falta testar no jogo

- [ ] Teleports: abrir a janela, filtrar, ver as informações de uma hunt e se teleportar. Precisa do servidor com o `hunt_teleports.lua`
- [ ] Compendium: o botão fica destacado ao entrar com notícia nova e apaga depois de abrir
- [ ] Task Board: abrir a loja e ver uma oferta de dois itens
- [ ] Trocar de perfil nas opções com o personagem online e ver se o bot acompanha
- [ ] Baixar a última versão da `main` quando a lista terminar, com executável e módulos juntos
- [ ] Botão XP Boost da barra de status: clicar e ver se a oferta abre
- [ ] Atalhos personalizados: usar um de magia e um de texto, com o chat ligado e desligado
- [ ] Weapon Proficiency: escolher um perk e clicar em Apply
- [ ] Exercise weapons nos dummies

## Feito

### 28/12/2026

- [x] Botão Teleports: janela com as abas Hunts (276) e Bosses (116), filtros, criaturas, imbuements, trinket, supplies, loot e o botão de teleporte (`modules/game_teleports`)

### 24/12/2026

- [x] Troca de idioma: um texto que já estava no idioma novo não é mais traduzido outra vez aos pedaços
- [x] Sueco aparece na lista de idiomas, com bandeira. Antes o arquivo existia, mas não dava para escolher
- [x] Textos em espanhol, alemão, sueco e polonês encurtados para caber nos botões e janelas
- [x] Traduções, segunda parte: mais 1.300 textos em cada um (menus, atalhos, condições, meses, casas, Weapon Proficiency). As telas de opções foram conferidas nos quatro idiomas
- [x] Traduções, primeira parte: cerca de 2.500 textos em cada um (espanhol, alemão, sueco e polonês). No português não faltava nenhum texto que precise de tradução
- [x] CI: 62 suítes de `tests/lua` rodam a cada push. As que dependem dos arquivos do jogo continuam no `tools/run_lua_tests.ps1`. A compilação tenta de novo quando um site de bibliotecas recusa o download
- [x] Suspeitas conferidas que não eram defeito do client:
  - Skills com altura menor: a janela do bot ocupava o painel, e as outras encolhem para caber
  - Seta das abas do chat: ainda havia abas que não cabiam
  - Slot do container: na ordenação manual, o primeiro slot livre é o marcado
  - Unjustified Points em inglês: trocar o idioma pelo menu traduz o título
  - Capturas com quadros anteriores: as 4 imagens são salvas, o teste olhava cedo demais
  - Quest Log no Compendium: a largura estreita vem do próprio texto oficial da página
  - Rótulo do Spell List: a fonte menor foi uma escolha nossa (`a52a3ed`)
  - Mapa da Cyclopedia: com os arquivos das subáreas, todos os testes passam
- [x] Notícias do jogo: o botão do Compendium fica destacado quando há notícia nova
- [x] Task Board: as ofertas duplas mostram os dois itens
- [x] Opções de escala mostram no máximo duas casas decimais
- [x] Hotkeys: o nome só é cortado quando não cabe na coluna, e o texto inteiro aparece na dica
- [x] Chamadas quebradas em código sem uso retiradas ou corrigidas
- [x] O log da sessão anterior fica guardado em `otclient.previous.log`
- [x] Action bar: se salvar falhar, o erro vai para o log
- [x] Loot Analyser: item que chega sem preço usa o valor da moeda ou do NPC
- [x] Boss Cooldowns: Esc sai da busca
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
