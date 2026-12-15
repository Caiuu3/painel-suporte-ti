<div align="center">

# Painel de Suporte da TI

**Os reparos que a TI faz todo dia no Windows, em um arquivo que abre com dois cliques.**

![Windows 10 e 11](https://img.shields.io/badge/Windows-10%20e%2011-0C4A6E?style=flat-square)
![PowerShell 5.1](https://img.shields.io/badge/PowerShell-5.1-0C4A6E?style=flat-square)
![Dependências: zero](https://img.shields.io/badge/depend%C3%AAncias-zero-0C4A6E?style=flat-square)
[![Testes](https://github.com/Caiuu3/painel-suporte-ti/actions/workflows/testes.yml/badge.svg)](https://github.com/Caiuu3/painel-suporte-ti/actions/workflows/testes.yml)

<img src="docs/menu.svg" alt="Menu do painel: 26 opções em duas colunas, separadas por assunto" width="900">

</div>

## Por que eu fiz

Quem trabalha com suporte repete as mesmas coisas em computador diferente. Limpar temporário, destravar fila de impressão, rodar DISM e SFC, resetar o Windows Update, descobrir por que a máquina perdeu o domínio. Nada disso é difícil, mas cada um tem seu comando, sua ordem e sua janela escondida do Windows.

Criei este painel para juntar as ações que nós da TI já fazemos e deixar tudo à mão. Copio um arquivo para a máquina, dou dois cliques e escolho um número. Ele roda os comandos, confere o resultado e diz em português o que deu certo e o que ainda precisa de atenção.

## O que dá para fazer

| Assunto | Opções |
|---|---|
| Problemas graves | Diagnosticar e reparar tela azul, coletar todos os logs da máquina |
| Manutenção | Limpar temporários e disco, rodar DISM e SFC, resetar o Windows Update, verificar o C: e a saúde do HD ou SSD |
| Rede e domínio | Ver a configuração, testar a conexão, limpar o DNS, resetar a rede, reparar a relação de confiança com o domínio |
| Impressão | Destravar a fila, listar as impressoras |
| Diagnóstico | Gerar a ficha do PC, ver o que está consumindo CPU e memória, consultar o histórico do painel |
| Drivers e atualizações | Achar dispositivos com erro, instalar drivers e atualizações do Windows |
| Office | Conferir a licença, abrir os portais do Microsoft 365 |

### Ele confere o próprio trabalho

Os reparos e testes terminam com uma lista de `[ OK  ]` e `[FALHA]`. Cada falha vem com o próximo passo.

<img src="docs/verificacao.svg" alt="Teste de conectividade em que só o domínio não responde, com a orientação de conferir o DNS e a VPN" width="760">

### Tela azul

A opção 24 lê o histórico dos últimos 60 dias, traduz os códigos de parada e cruza isso com erros de disco, de memória e drivers instalados há pouco tempo. No fim, aponta a causa mais provável. Se você confirmar, ela também faz os reparos e agenda o teste de memória.

### Coleta de logs

Quando o problema não é óbvio, a opção 25 junta o estado da máquina em um `.txt`, com os alertas no topo, e em um `.zip` com minidumps e logs do Windows. Dá para ler com calma no seu computador ou pedir ajuda a uma IA.

Antes de mandar para alguém de fora, revise: a coleta traz nomes de usuários, IPs, número de série e programas instalados.

### Windows que não liga

O mesmo arquivo funciona no Prompt de Comando do ambiente de recuperação (WinRE). Ele percebe onde está e abre outro menu, com reparo de boot, `chkdsk`, SFC e DISM offline, BitLocker e desfazer uma atualização que travou.

## Como usar

1. Baixe o projeto em **Code > Download ZIP** e extraia. Só o `PainelSuporteTI.cmd` precisa ir para a máquina atendida.
2. Dê dois cliques no arquivo e aceite o pedido de administrador.
3. Digite o número da opção.

Se o Windows não iniciar, abra **Solucionar problemas > Opções avançadas > Prompt de Comando** e rode o arquivo pelo pendrive, trocando a letra se precisar:

```bat
E:\PainelSuporteTI.cmd
```

> **Leia a pergunta antes de responder S.** O painel roda como administrador. Ele pede confirmação antes de reparos demorados e de reiniciar, mas a limpeza de temporários (opção 1) começa assim que você a escolhe. Teste em uma máquina antes de usar em várias.

## Adapte para a sua empresa

Ele funciona sem configurar nada e detecta o domínio sozinho. Se quiser mudar algo, edite o bloco `CONFIGURAÇÃO`, no começo da parte em PowerShell:

| Variável | Para que serve |
|---|---|
| `$Empresa` | Nome que aparece no topo do menu |
| `$NomePasta` | Pasta criada em `C:\ProgramData` para logs, fichas e coletas |
| `$Dominio`, `$NetBIOS` | Domínio da rede, se você não quiser a detecção automática |
| `$ServidorDC` | Nome do servidor que aparece nas dicas |
| `$PastaRedeTI` | Pasta de rede que recebe as coletas e as fichas |
| `$DiasRetencao` | Depois de quantos dias apagar coletas e transcrições antigas (90 por padrão) |

Salve em UTF-8 **sem BOM** e com quebras de linha CRLF. Com BOM, o `cmd` não entende a primeira linha.

## Como funciona por dentro

```mermaid
flowchart TD
  A["PainelSuporteTI.cmd"] --> B{"O Windows ligou?"}
  B -->|sim| C["Pede administrador"]
  C --> D["PowerShell lê o resto do arquivo"]
  D --> E["Painel com 26 opções"]
  B -->|não, está no WinRE| F["Menu de recuperação em lote"]
```

O arquivo é um script em lote e um script em PowerShell ao mesmo tempo. Escolhi esse formato porque um `.ps1` não abre com dois cliques, e um `.cmd` qualquer pessoa consegue abrir no Bloco de Notas e ler antes de executar.

Alguns cuidados que o uso pede:

- A TI costuma aceitar o pedido de administrador com a própria conta. O painel descobre quem está logado na tela para olhar o perfil da pessoa certa.
- A saída de vários comandos muda com o idioma do Windows. Sempre que dá, o painel usa códigos de retorno e eventos em vez de procurar texto.
- A pasta `Ferramentas` só aceita gravação de administradores, porque o painel executa o que encontra nela.
- Tudo o que foi feito fica registrado em `C:\ProgramData\PainelSuporteTI\Logs`.

Para rodar os testes, que não alteram a máquina:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests\Testar-Painel.ps1
```

## Quem fez

Sou o **Caio Rodrigues** e trabalho com TI. Criei o painel a partir da rotina de suporte: escolhi o que entrava, defini como cada opção devia funcionar e fui ajustando. Programei com a ajuda do Claude Code.

---

<sub>Os nomes de computador, usuário e domínio nas imagens são inventados.</sub>
