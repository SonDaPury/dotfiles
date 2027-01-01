# The following lines were added by Docker Desktop to add commands to your PATH.
export PATH="$PATH:/Users/son/.docker/bin"
# End of Docker Desktop section.

if status is-interactive
    # Commands to run in interactive sessions can go here
    # 1. Tắt thông báo chào mừng mặc định
    set -g fish_greeting ""

    # 2. Thiết lập biến môi trường
    set -gx EDITOR nvim # hoặc nvim, vim, code
    set -gx CPPFLAGS -I/opt/homebrew/opt/openjdk@21/include

    # Alias / Abbreviations tiện ích (gợi ý dùng abbr thay vì alias)
    abbr -a ll "eza -la --icons always"
    abbr -a tree "eza -la --icons always --tree"
    abbr -a vi nvim
    abbr -a tmn "tmux new -s"
    abbr -a tma "tmux attach -t"
    abbr -a tmd "tmux detach"
    abbr -a gc "~/Workspaces/dotfiles/scripts/git/git-commit/git-commit.sh"
    abbr -a gcv "~/Workspaces/dotfiles/scripts/git/git-commit/git-commit-vti.sh"
    abbr -a gcr "~/Workspaces/dotfiles/scripts/git/git-commit/git-commit-again.sh"
    abbr -a grc "/Users/son/Workspaces/dotfiles/scripts/git/git-reset-commit/reset_commit.sh"
    abbr -a chat-history "python3 /Users/son/Workspaces/dotfiles/scripts/AI/manage-chat-history/manage_chat.py"


    # Tự động nạp fnm và kích hoạt đổi phiên bản Node khi cd vào thư mục có file .nvmrc / .node-version
    fnm env --use-on-cd --shell fish | source

    # Cấu hình Zoxide ghi đè lệnh cd
    zoxide init --cmd cd fish | source

    # Cấu hình Starship (Promts đẹp)
    starship init fish | source

end

fish_add_path /opt/homebrew/bin
fish_add_path /opt/homebrew/opt/bc/bin
fish_add_path /opt/homebrew/opt/coreutils/libexec/gnubin
fish_add_path /opt/homebrew/opt/gawk/libexec/gnubin
fish_add_path /opt/homebrew/opt/gnu-sed/libexec/gnubin
fish_add_path /opt/homebrew/opt/openjdk@21/bin


# Added by Antigravity IDE
fish_add_path /Users/son/.antigravity-ide/antigravity-ide/bin
export PATH="$HOME/.local/bin:$PATH"
