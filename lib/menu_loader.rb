# frozen_string_literal: true

require 'json'

# Модуль для загрузки данных меню из JSON файлов
module MenuLoader
  # Загружает все данные меню из файлов
  # @return [Hash] Хэш с данными меню в том же формате, что и старая MENU_DATA
  def self.load_menu_data
    menu_data = {}
    
    # Получаем путь к папке data
    data_path = File.expand_path('../data', __dir__)
    
    # Проходим по всем директориям ресторанов
    Dir.glob(File.join(data_path, '*')).each do |restaurant_dir|
      next unless File.directory?(restaurant_dir)
      
      restaurant_name = normalize_restaurant_name(File.basename(restaurant_dir))
      menu_data[restaurant_name] = {}
      
      # Проходим по всем JSON файлам в директории ресторана
      Dir.glob(File.join(restaurant_dir, '*.json')).each do |category_file|
        category_name = normalize_category_name(File.basename(category_file, '.json'))
        
        begin
          category_data = JSON.parse(File.read(category_file))
          menu_data[restaurant_name][category_name] = category_data
        rescue JSON::ParserError => e
          puts "Ошибка загрузки файла #{category_file}: #{e.message}"
        rescue StandardError => e
          puts "Ошибка чтения файла #{category_file}: #{e.message}"
        end
      end
    end
    
    menu_data
  end
  
  private
  
  # Нормализует название ресторана
  def self.normalize_restaurant_name(dir_name)
    case dir_name.downcase
    when 'newbar'
      'NewBar'
    when 'bird'
      'Bird'
    else
      dir_name
    end
  end
  
  # Нормализует название категории
  def self.normalize_category_name(file_name)
    case file_name.downcase
    when 'завтраки'
      'Завтраки'
    when 'стартеры'
      'Стартеры'
    when 'боулы'
      'Боулы'
    when 'салаты'
      'Салаты'
    when 'супы'
      'Супы'
    when 'горячее'
      'Горячее'
    when 'бургеры_и_тосты'
      'Бургеры & Тосты'
    when 'десерты'
      'Десерты'
    when 'напитки'
      'Напитки'
    when 'коктейли'
      'Коктейли'
    when 'портвейны_и_ликёры'
      'Портвейны и ликёры'
    when 'роллы'
      'Роллы'
    when 'маки'
      'Маки'
    when 'special_cocktails'
      'Special Cocktails'
    # NewBar новые категории
    when 'special_drinks'
      'Special Drinks'
    when 'zero_alcohol_spirit'
      'Zero Alcohol Spirit'
    when 'безалкогольные_напитки'
      'Безалкогольные напитки'
    when 'белое_вино'
      'Белое вино'
    when 'игристое_вино'
      'Игристое вино'
    when 'красное_вино'
      'Красное вино'
    when 'крепкий_алкоголь'
      'Крепкий алкоголь'
    when 'пиво'
      'Пиво'
    when 'розовое_вино'
      'Розовое вино'
    # Bird уникальные категории
    when 'special_hookah'
      'Special Hookah'
    when 'special'
      'Special'
    else
      # Преобразуем имя файла в читаемое название
      file_name.gsub('_', ' ').split.map(&:capitalize).join(' ')
    end
  end
end
