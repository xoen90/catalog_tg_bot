#!/usr/bin/env ruby

require 'json'
require 'fileutils'

class MenuParser
  def initialize
    @venue_mapping = {
      'Bird' => 'bird',
      'Newbar' => 'newbar'
    }
    
    # Маппинг названий категорий из JSON на имена файлов
    @category_mapping = {
      # Общие категории
      'Завтраки' => 'завтраки',
      'Стартеры' => 'стартеры', 
      'Салаты' => 'салаты',
      'Супы' => 'супы',
      'Горячее' => 'горячее',
      'Десерты' => 'десерты',
      'Коктейли' => 'коктейли',
      'Напитки' => 'напитки',
      
      # Специфичные для Bird
      'Роллы' => 'роллы',
      'Маки' => 'маки',
      'Специальные коктейли' => 'special_cocktails',
      
      # Специфичные для Newbar
      'Боулы' => 'боулы',
      'Бургеры и тосты' => 'бургеры_и_тосты',
      'Портвейны и ликёры' => 'портвейны_и_ликёры'
    }
  end

  def parse_venue_file(file_path, venue_name)
    puts "Парсинг #{file_path} для #{venue_name}..."
    
    # Читаем файл по частям для экономии памяти
    content = File.read(file_path)
    data = JSON.parse(content)
    
    # Ищем данные меню в структуре
    menu_data = extract_menu_data(data)
    
    if menu_data.nil?
      puts "Не удалось найти данные меню в файле #{file_path}"
      return
    end
    
    # Группируем по категориям и сохраняем
    grouped_menu = group_by_categories(menu_data)
    save_categories(grouped_menu, venue_name.downcase)
    
    puts "Завершено парсинг для #{venue_name}"
  end

  private

  def extract_menu_data(data)
    # Ищем меню в разных возможных местах в JSON структуре
    menu_sections = nil
    
    if data.dig('props', 'pageProps', 'venueResponse', 'venue', 'menu')
      menu_sections = data.dig('props', 'pageProps', 'venueResponse', 'venue', 'menu', 'sections')
    elsif data.dig('props', 'pageProps', 'venueResponse', 'menu')
      menu_sections = data.dig('props', 'pageProps', 'venueResponse', 'menu', 'sections')
    elsif data.dig('props', 'pageProps', 'menu')
      menu_sections = data.dig('props', 'pageProps', 'menu', 'sections')
    elsif data.dig('menu', 'sections')
      menu_sections = data.dig('menu', 'sections')
    end
    
    # Пробуем альтернативные структуры
    if menu_sections.nil?
      # Ищем через все ключи, содержащие menu
      search_menu_recursive(data)
    else
      menu_sections
    end
  end

  def search_menu_recursive(obj, path = [])
    case obj
    when Hash
      obj.each do |key, value|
        if key.to_s.downcase.include?('menu') && value.is_a?(Hash) && value['sections']
          return value['sections']
        elsif key.to_s == 'sections' && value.is_a?(Array) && !value.empty?
          # Проверяем, что это похоже на секции меню
          first_section = value.first
          if first_section.is_a?(Hash) && (first_section['name'] || first_section['title']) && first_section['items']
            return value
          end
        end
        
        result = search_menu_recursive(value, path + [key])
        return result if result
      end
    when Array
      obj.each_with_index do |item, index|
        result = search_menu_recursive(item, path + [index])
        return result if result
      end
    end
    
    nil
  end

  def group_by_categories(menu_sections)
    grouped = {}
    
    menu_sections.each do |section|
      section_name = section['name'] || section['title'] || 'Без названия'
      items = section['items'] || []
      
      # Находим соответствующий файл для категории
      category_file = find_category_file(section_name)
      
      if category_file
        grouped[category_file] ||= []
        
        items.each do |item|
          grouped[category_file] << {
            'name' => item['name'] || item['title'] || 'Без названия',
            'description' => extract_description(item),
            'photo' => extract_photo_url(item)
          }
        end
      else
        puts "Неизвестная категория: #{section_name}"
      end
    end
    
    grouped
  end

  def find_category_file(section_name)
    @category_mapping.each do |pattern, file_name|
      if section_name.include?(pattern) || pattern.include?(section_name)
        return file_name
      end
    end
    
    # Пробуем точное соответствие (без учета регистра)
    @category_mapping[section_name] || @category_mapping.values.find { |v| v.downcase == section_name.downcase }
  end

  def extract_description(item)
    description = item['description'] || item['ingredients'] || item['composition'] || ''
    
    # Если есть цена, можем её добавить в описание
    if item['price'] && item['price']['amount']
      currency = item['price']['currency'] || 'руб'
      description += " (#{item['price']['amount']} #{currency})" unless description.include?(item['price']['amount'].to_s)
    end
    
    description
  end

  def extract_photo_url(item)
    photo_url = nil
    
    if item['photo']
      if item['photo'].is_a?(String)
        photo_url = item['photo']
      elsif item['photo'].is_a?(Hash)
        photo_url = item['photo']['url'] || item['photo']['src'] || item['photo']['href']
      end
    end
    
    # Альтернативные поля для фото
    photo_url ||= item['image'] || item['picture'] || item['imageUrl'] || item['photoUrl']
    
    photo_url || ''
  end

  def save_categories(grouped_menu, venue_name)
    base_dir = "data/#{venue_name}"
    FileUtils.mkdir_p(base_dir)
    
    grouped_menu.each do |category, items|
      file_path = File.join(base_dir, "#{category}.json")
      
      File.open(file_path, 'w') do |file|
        file.write(JSON.pretty_generate(items, indent: '  '))
      end
      
      puts "Сохранено #{items.length} элементов в #{file_path}"
    end
  end
end

# Основная логика
if __FILE__ == $0
  parser = MenuParser.new
  
  # Парсим файлы меню
  venues = {
    'Bird' => 'Bird.json',
    'Newbar' => 'Newbar.json'
  }
  
  venues.each do |venue_name, file_path|
    if File.exist?(file_path)
      parser.parse_venue_file(file_path, venue_name)
    else
      puts "Файл #{file_path} не найден"
    end
  end
  
  puts "Парсинг завершён!"
end
