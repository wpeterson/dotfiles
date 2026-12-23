wpeterson-dotfiles
===============
Personal dotfiles/config and helpful scripts for development.

Getting Started
===============
Checkout this repo and then run the bootstrap script to symlink the contents in to you home directory.

    $> git clone git@github.com:wpeterson/dotfiles.git
    $> ./bootstrap
    Linking /Users/wpeterson/.bash_profile
    Linking /Users/wpeterson/.chef
    Linking /Users/wpeterson/.gemrc
    Linking /Users/wpeterson/.gitconfig
    Linking /Users/wpeterson/.zshrc
    Linking /Users/wpeterson/scripts

Homebrew Packages
===============
Bootstrap links `.Brewfile` to `~/.Brewfile`, which Homebrew uses as the global Brewfile. Bootstrap doesn't install anything itself, so run:

    $> brew bundle install --global
