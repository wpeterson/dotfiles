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

Sublime Text
===============
Bootstrap links `SublimeText/User` to Sublime Text's `Packages/User` directory, so changes made in the app show up here as diffs.

On a new Mac, run Tools > Install Package Control. It then installs the packages listed in `Package Control.sublime-settings`. If Sublime Text was opened before bootstrap ran, quit it, move the existing `Packages/User` away, and run bootstrap again.
