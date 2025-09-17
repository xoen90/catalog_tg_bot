#!/usr/bin/env ruby
# frozen_string_literal: true

require 'telegram/bot'
require 'json'
require_relative 'lib/menu_loader'
require_relative 'lib/food_bot'

# Запуск бота
if __FILE__ == $0
  puts 'Запуск Telegram бота каталога блюд...'
  puts 'Подключение к Telegram API...'

  bot = FoodBot.new
  bot.start
end
