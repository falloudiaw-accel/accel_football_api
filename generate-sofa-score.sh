#!/bin/bash

echo "⚽ Création du projet API Football..."

# Création de la structure de répertoires
mkdir football-api
cd football-api
mkdir -p app/models
mkdir -p app/api/v1
mkdir -p app/services
mkdir -p app/utils
mkdir -p tests
mkdir -p docker
mkdir -p migrations/versions
echo "📁 Structure de répertoires créée..."

# Création des fichiers Python

# Fichier principal de l'application
cat > app/__init__.py << 'EOF'
from flask import Flask
from flask_sqlalchemy import SQLAlchemy
from flask_migrate import Migrate
from flask_cors import CORS
from app.config import Config

db = SQLAlchemy()
migrate = Migrate()

def create_app(config_class=Config):
    app = Flask(__name__)
    app.config.from_object(config_class)
    
    CORS(app)
    db.init_app(app)
    migrate.init_app(app, db)
    
    from app.api.routes import api_bp
    app.register_blueprint(api_bp, url_prefix='/api')
    
    return app
EOF

# Configuration
cat > app/config.py << 'EOF'
import os
from dotenv import load_dotenv

load_dotenv()

class Config:
    SECRET_KEY = os.environ.get('SECRET_KEY') or 'dev-secret-key-change-in-production'
    SQLALCHEMY_DATABASE_URI = os.environ.get('DATABASE_URL') or \
        'postgresql://football_user:password@localhost:5432/football_db'
    SQLALCHEMY_TRACK_MODIFICATIONS = False
    SOFASCORE_CACHE_TIMEOUT = int(os.environ.get('SOFASCORE_CACHE_TIMEOUT', 300))
    DEBUG = os.environ.get('FLASK_DEBUG', 'False').lower() in ('true', '1', 't')
    
class DevelopmentConfig(Config):
    DEBUG = True
    
class TestingConfig(Config):
    TESTING = True
    SQLALCHEMY_DATABASE_URI = os.environ.get('TEST_DATABASE_URL') or \
        'postgresql://test_user:password@localhost:5432/football_test_db'
    
class ProductionConfig(Config):
    DEBUG = False
EOF

# Modèles

# Modèle Équipe
cat > app/models/__init__.py << 'EOF'
from app.models.team import Team
from app.models.match import Match
from app.models.player import Player

__all__ = ['Team', 'Match', 'Player']
EOF

cat > app/models/team.py << 'EOF'
from app import db
from datetime import datetime

class Team(db.Model):
    __tablename__ = 'teams'
    
    id = db.Column(db.Integer, primary_key=True)
    sofascore_id = db.Column(db.Integer, unique=True, nullable=False)
    name = db.Column(db.String(100), nullable=False)
    short_name = db.Column(db.String(50))
    country = db.Column(db.String(50))
    logo_url = db.Column(db.String(255))
    founded = db.Column(db.Integer)
    stadium = db.Column(db.String(100))
    stadium_capacity = db.Column(db.Integer)
    
    # Relations
    home_matches = db.relationship('Match', 
                                  foreign_keys='Match.home_team_id',
                                  backref='home_team_rel',
                                  lazy='dynamic')
    away_matches = db.relationship('Match', 
                                  foreign_keys='Match.away_team_id',
                                  backref='away_team_rel',
                                  lazy='dynamic')
    players = db.relationship('Player', backref='team', lazy='dynamic')
    
    created_at = db.Column(db.DateTime, default=datetime.utcnow)
    updated_at = db.Column(db.DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)
    
    def to_dict(self):
        return {
            'id': self.id,
            'sofascore_id': self.sofascore_id,
            'name': self.name,
            'short_name': self.short_name,
            'country': self.country,
            'logo_url': self.logo_url,
            'founded': self.founded,
            'stadium': self.stadium,
            'stadium_capacity': self.stadium_capacity,
            'created_at': self.created_at.isoformat() if self.created_at else None,
            'updated_at': self.updated_at.isoformat() if self.updated_at else None
        }
EOF

# Modèle Match
cat > app/models/match.py << 'EOF'
from app import db
from datetime import datetime

class Match(db.Model):
    __tablename__ = 'matches'
    
    id = db.Column(db.Integer, primary_key=True)
    sofascore_id = db.Column(db.Integer, unique=True, nullable=False)
    home_team_id = db.Column(db.Integer, db.ForeignKey('teams.id'), nullable=False)
    away_team_id = db.Column(db.Integer, db.ForeignKey('teams.id'), nullable=False)
    
    # Score
    home_score = db.Column(db.Integer)
    away_score = db.Column(db.Integer)
    home_score_ht = db.Column(db.Integer)  # Halftime
    away_score_ht = db.Column(db.Integer)
    home_score_ft = db.Column(db.Integer)  # Fulltime
    away_score_ft = db.Column(db.Integer)
    
    # Informations du match
    competition = db.Column(db.String(100))
    round = db.Column(db.String(50))
    status = db.Column(db.String(20))  # scheduled, live, finished, postponed
    match_date = db.Column(db.DateTime, nullable=False)
    venue = db.Column(db.String(100))
    attendance = db.Column(db.Integer)
    referee = db.Column(db.String(100))
    
    # Statistiques
    possession_home = db.Column(db.Integer)  # Pourcentage
    possession_away = db.Column(db.Integer)
    shots_home = db.Column(db.Integer)
    shots_away = db.Column(db.Integer)
    shots_on_target_home = db.Column(db.Integer)
    shots_on_target_away = db.Column(db.Integer)
    corners_home = db.Column(db.Integer)
    corners_away = db.Column(db.Integer)
    fouls_home = db.Column(db.Integer)
    fouls_away = db.Column(db.Integer)
    yellow_cards_home = db.Column(db.Integer)
    yellow_cards_away = db.Column(db.Integer)
    red_cards_home = db.Column(db.Integer)
    red_cards_away = db.Column(db.Integer)
    
    created_at = db.Column(db.DateTime, default=datetime.utcnow)
    updated_at = db.Column(db.DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)
    
    def to_dict(self):
        return {
            'id': self.id,
            'sofascore_id': self.sofascore_id,
            'home_team': self.home_team_rel.to_dict() if self.home_team_rel else None,
            'away_team': self.away_team_rel.to_dict() if self.away_team_rel else None,
            'home_score': self.home_score,
            'away_score': self.away_score,
            'competition': self.competition,
            'round': self.round,
            'status': self.status,
            'match_date': self.match_date.isoformat() if self.match_date else None,
            'venue': self.venue,
            'attendance': self.attendance,
            'referee': self.referee,
            'statistics': {
                'possession': {'home': self.possession_home, 'away': self.possession_away},
                'shots': {'home': self.shots_home, 'away': self.shots_away},
                'shots_on_target': {'home': self.shots_on_target_home, 'away': self.shots_on_target_away},
                'corners': {'home': self.corners_home, 'away': self.corners_away},
                'fouls': {'home': self.fouls_home, 'away': self.fouls_away},
                'cards': {
                    'yellow': {'home': self.yellow_cards_home, 'away': self.yellow_cards_away},
                    'red': {'home': self.red_cards_home, 'away': self.red_cards_away}
                }
            },
            'created_at': self.created_at.isoformat() if self.created_at else None,
            'updated_at': self.updated_at.isoformat() if self.updated_at else None
        }
EOF

# Modèle Joueur
cat > app/models/player.py << 'EOF'
from app import db
from datetime import datetime

class Player(db.Model):
    __tablename__ = 'players'
    
    id = db.Column(db.Integer, primary_key=True)
    sofascore_id = db.Column(db.Integer, unique=True, nullable=False)
    team_id = db.Column(db.Integer, db.ForeignKey('teams.id'), nullable=False)
    
    # Informations personnelles
    name = db.Column(db.String(100), nullable=False)
    full_name = db.Column(db.String(150))
    nationality = db.Column(db.String(50))
    birth_date = db.Column(db.Date)
    age = db.Column(db.Integer)
    height = db.Column(db.Integer)  # en cm
    weight = db.Column(db.Integer)  # en kg
    position = db.Column(db.String(50))  # GK, DF, MF, FW
    shirt_number = db.Column(db.Integer)
    
    # Statistiques (pour la saison)
    matches_played = db.Column(db.Integer, default=0)
    minutes_played = db.Column(db.Integer, default=0)
    goals = db.Column(db.Integer, default=0)
    assists = db.Column(db.Integer, default=0)
    yellow_cards = db.Column(db.Integer, default=0)
    red_cards = db.Column(db.Integer, default=0)
    
    # Market value
    market_value = db.Column(db.Float)
    market_value_currency = db.Column(db.String(10))
    
    photo_url = db.Column(db.String(255))
    
    created_at = db.Column(db.DateTime, default=datetime.utcnow)
    updated_at = db.Column(db.DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)
    
    def to_dict(self):
        return {
            'id': self.id,
            'sofascore_id': self.sofascore_id,
            'team_id': self.team_id,
            'name': self.name,
            'full_name': self.full_name,
            'nationality': self.nationality,
            'birth_date': self.birth_date.isoformat() if self.birth_date else None,
            'age': self.age,
            'height': self.height,
            'weight': self.weight,
            'position': self.position,
            'shirt_number': self.shirt_number,
            'statistics': {
                'matches_played': self.matches_played,
                'minutes_played': self.minutes_played,
                'goals': self.goals,
                'assists': self.assists,
                'yellow_cards': self.yellow_cards,
                'red_cards': self.red_cards
            },
            'market_value': self.market_value,
            'market_value_currency': self.market_value_currency,
            'photo_url': self.photo_url,
            'created_at': self.created_at.isoformat() if self.created_at else None,
            'updated_at': self.updated_at.isoformat() if self.updated_at else None
        }
EOF

# Routes API
cat > app/api/__init__.py << 'EOF'
# Package API
EOF

cat > app/api/routes.py << 'EOF'
from flask import Blueprint, jsonify, request
from app.api.v1 import matches, teams, players

api_bp = Blueprint('api', __name__)

@api_bp.route('/')
def index():
    return jsonify({
        'message': 'Football API',
        'version': '1.0',
        'endpoints': {
            'matches': '/api/matches',
            'teams': '/api/teams',
            'players': '/api/players'
        }
    })

@api_bp.route('/health')
def health_check():
    return jsonify({'status': 'healthy'}), 200

# Register blueprints
api_bp.register_blueprint(matches.bp, url_prefix='/matches')
api_bp.register_blueprint(teams.bp, url_prefix='/teams')
api_bp.register_blueprint(players.bp, url_prefix='/players')
EOF

# Endpoints Matches
cat > app/api/v1/__init__.py << 'EOF'
# API Version 1
EOF

cat > app/api/v1/matches.py << 'EOF'
from flask import Blueprint, jsonify, request
from app import db
from app.models.match import Match
from app.models.team import Team
from datetime import datetime, timedelta
from sqlalchemy import or_

bp = Blueprint('matches', __name__)

@bp.route('/', methods=['GET'])
def get_matches():
    """Récupérer tous les matches avec filtres"""
    page = request.args.get('page', 1, type=int)
    per_page = request.args.get('per_page', 20, type=int)
    status = request.args.get('status')
    competition = request.args.get('competition')
    team_id = request.args.get('team_id')
    date_from = request.args.get('date_from')
    date_to = request.args.get('date_to')
    
    query = Match.query
    
    if status:
        query = query.filter(Match.status == status)
    
    if competition:
        query = query.filter(Match.competition.ilike(f'%{competition}%'))
    
    if team_id:
        query = query.filter(
            or_(
                Match.home_team_id == team_id,
                Match.away_team_id == team_id
            )
        )
    
    if date_from:
        try:
            date_from_obj = datetime.fromisoformat(date_from.replace('Z', '+00:00'))
            query = query.filter(Match.match_date >= date_from_obj)
        except ValueError:
            return jsonify({'error': 'Invalid date_from format. Use ISO format.'}), 400
    
    if date_to:
        try:
            date_to_obj = datetime.fromisoformat(date_to.replace('Z', '+00:00'))
            query = query.filter(Match.match_date <= date_to_obj)
        except ValueError:
            return jsonify({'error': 'Invalid date_to format. Use ISO format.'}), 400
    
    matches = query.order_by(Match.match_date.desc()).paginate(
        page=page, per_page=per_page, error_out=False
    )
    
    return jsonify({
        'matches': [match.to_dict() for match in matches.items],
        'total': matches.total,
        'pages': matches.pages,
        'current_page': matches.page
    })

@bp.route('/<int:match_id>', methods=['GET'])
def get_match(match_id):
    """Récupérer un match spécifique"""
    match = Match.query.get_or_404(match_id)
    return jsonify(match.to_dict())

@bp.route('/today', methods=['GET'])
def get_today_matches():
    """Récupérer les matches d'aujourd'hui"""
    today = datetime.utcnow().date()
    start_date = datetime.combine(today, datetime.min.time())
    end_date = datetime.combine(today, datetime.max.time())
    
    matches = Match.query.filter(
        Match.match_date >= start_date,
        Match.match_date <= end_date
    ).order_by(Match.match_date).all()
    
    return jsonify({'matches': [match.to_dict() for match in matches]})

@bp.route('/upcoming', methods=['GET'])
def get_upcoming_matches():
    """Récupérer les prochains matches"""
    now = datetime.utcnow()
    
    matches = Match.query.filter(
        Match.match_date >= now,
        Match.status == 'scheduled'
    ).order_by(Match.match_date).limit(20).all()
    
    return jsonify({'matches': [match.to_dict() for match in matches]})

@bp.route('/head-to-head/<int:team1_id>/<int:team2_id>', methods=['GET'])
def get_head_to_head(team1_id, team2_id):
    """Récupérer l'historique des confrontations entre deux équipes"""
    matches = Match.query.filter(
        ((Match.home_team_id == team1_id) & (Match.away_team_id == team2_id)) |
        ((Match.home_team_id == team2_id) & (Match.away_team_id == team1_id))
    ).order_by(Match.match_date.desc()).all()
    
    return jsonify({'matches': [match.to_dict() for match in matches]})
EOF

# Endpoints Teams
cat > app/api/v1/teams.py << 'EOF'
from flask import Blueprint, jsonify, request
from app import db
from app.models.team import Team
from app.models.match import Match

bp = Blueprint('teams', __name__)

@bp.route('/', methods=['GET'])
def get_teams():
    """Récupérer toutes les équipes"""
    page = request.args.get('page', 1, type=int)
    per_page = request.args.get('per_page', 20, type=int)
    country = request.args.get('country')
    name = request.args.get('name')
    
    query = Team.query
    
    if country:
        query = query.filter(Team.country.ilike(f'%{country}%'))
    
    if name:
        query = query.filter(Team.name.ilike(f'%{name}%'))
    
    teams = query.order_by(Team.name).paginate(
        page=page, per_page=per_page, error_out=False
    )
    
    return jsonify({
        'teams': [team.to_dict() for team in teams.items],
        'total': teams.total,
        'pages': teams.pages,
        'current_page': teams.page
    })

@bp.route('/<int:team_id>', methods=['GET'])
def get_team(team_id):
    """Récupérer une équipe spécifique"""
    team = Team.query.get_or_404(team_id)
    return jsonify(team.to_dict())

@bp.route('/<int:team_id>/matches', methods=['GET'])
def get_team_matches(team_id):
    """Récupérer les matches d'une équipe"""
    page = request.args.get('page', 1, type=int)
    per_page = request.args.get('per_page', 10, type=int)
    season = request.args.get('season')
    
    matches = Match.query.filter(
        (Match.home_team_id == team_id) | (Match.away_team_id == team_id)
    ).order_by(Match.match_date.desc()).paginate(
        page=page, per_page=per_page, error_out=False
    )
    
    return jsonify({
        'matches': [match.to_dict() for match in matches.items],
        'total': matches.total,
        'pages': matches.pages,
        'current_page': matches.page
    })

@bp.route('/<int:team_id>/statistics', methods=['GET'])
def get_team_statistics(team_id):
    """Récupérer les statistiques d'une équipe"""
    team = Team.query.get_or_404(team_id)
    
    # Calculer les statistiques basiques
    home_matches = Match.query.filter_by(home_team_id=team_id).all()
    away_matches = Match.query.filter_by(away_team_id=team_id).all()
    all_matches = home_matches + away_matches
    
    wins = 0
    draws = 0
    losses = 0
    goals_for = 0
    goals_against = 0
    
    for match in all_matches:
        if match.status == 'finished' and match.home_score is not None and match.away_score is not None:
            if match.home_team_id == team_id:
                goals_for += match.home_score
                goals_against += match.away_score
                if match.home_score > match.away_score:
                    wins += 1
                elif match.home_score == match.away_score:
                    draws += 1
                else:
                    losses += 1
            else:
                goals_for += match.away_score
                goals_against += match.home_score
                if match.away_score > match.home_score:
                    wins += 1
                elif match.away_score == match.home_score:
                    draws += 1
                else:
                    losses += 1
    
    total_matches = wins + draws + losses
    points = wins * 3 + draws
    
    return jsonify({
        'team': team.to_dict(),
        'statistics': {
            'matches_played': total_matches,
            'wins': wins,
            'draws': draws,
            'losses': losses,
            'goals_for': goals_for,
            'goals_against': goals_against,
            'goal_difference': goals_for - goals_against,
            'points': points,
            'win_percentage': round((wins / total_matches * 100), 2) if total_matches > 0 else 0
        }
    })
EOF

# Endpoints Players
cat > app/api/v1/players.py << 'EOF'
from flask import Blueprint, jsonify, request
from app import db
from app.models.player import Player
from app.models.team import Team

bp = Blueprint('players', __name__)

@bp.route('/', methods=['GET'])
def get_players():
    """Récupérer tous les joueurs"""
    page = request.args.get('page', 1, type=int)
    per_page = request.args.get('per_page', 20, type=int)
    team_id = request.args.get('team_id')
    position = request.args.get('position')
    nationality = request.args.get('nationality')
    name = request.args.get('name')
    
    query = Player.query
    
    if team_id:
        query = query.filter(Player.team_id == team_id)
    
    if position:
        query = query.filter(Player.position == position)
    
    if nationality:
        query = query.filter(Player.nationality.ilike(f'%{nationality}%'))
    
    if name:
        query = query.filter(Player.name.ilike(f'%{name}%'))
    
    players = query.order_by(Player.name).paginate(
        page=page, per_page=per_page, error_out=False
    )
    
    return jsonify({
        'players': [player.to_dict() for player in players.items],
        'total': players.total,
        'pages': players.pages,
        'current_page': players.page
    })

@bp.route('/<int:player_id>', methods=['GET'])
def get_player(player_id):
    """Récupérer un joueur spécifique"""
    player = Player.query.get_or_404(player_id)
    return jsonify(player.to_dict())

@bp.route('/top/scorers', methods=['GET'])
def get_top_scorers():
    """Récupérer les meilleurs buteurs"""
    limit = request.args.get('limit', 10, type=int)
    
    players = Player.query.order_by(Player.goals.desc()).limit(limit).all()
    
    return jsonify({'players': [player.to_dict() for player in players]})

@bp.route('/top/assists', methods=['GET'])
def get_top_assists():
    """Récupérer les meilleurs passeurs"""
    limit = request.args.get('limit', 10, type=int)
    
    players = Player.query.order_by(Player.assists.desc()).limit(limit).all()
    
    return jsonify({'players': [player.to_dict() for player in players]})

@bp.route('/team/<int:team_id>', methods=['GET'])
def get_team_players(team_id):
    """Récupérer les joueurs d'une équipe spécifique"""
    team = Team.query.get_or_404(team_id)
    
    players = Player.query.filter_by(team_id=team_id).order_by(
        Player.position, Player.shirt_number
    ).all()
    
    return jsonify({
        'team': team.to_dict(),
        'players': [player.to_dict() for player in players]
    })
EOF

# Service Sofascore
cat > app/services/__init__.py << 'EOF'
# Services package
EOF

cat > app/services/sofascore_service.py << 'EOF'
from sofascore_wrapper import Sofascore
from datetime import datetime
import logging
import time

logger = logging.getLogger(__name__)

class SofascoreService:
    def __init__(self, cache_timeout=300):
        """
        Service pour interagir avec l'API Sofascore
        
        Args:
            cache_timeout: Durée de mise en cache en secondes
        """
        self.client = Sofascore()
        self.cache_timeout = cache_timeout
        self._cache = {}
        
    def _get_from_cache(self, key):
        """Récupérer des données du cache"""
        if key in self._cache:
            data, timestamp = self._cache[key]
            if time.time() - timestamp < self.cache_timeout:
                return data
        return None
    
    def _set_to_cache(self, key, data):
        """Stocker des données dans le cache"""
        self._cache[key] = (data, time.time())
        
    def get_matches_by_date(self, date=None):
        """
        Récupérer les matches pour une date spécifique
        
        Args:
            date: Date au format 'YYYY-MM-DD' (par défaut aujourd'hui)
            
        Returns:
            Liste des matches
        """
        if date is None:
            date = datetime.now().strftime('%Y-%m-%d')
            
        cache_key = f"matches_{date}"
        cached_data = self._get_from_cache(cache_key)
        if cached_data:
            return cached_data
            
        try:
            matches = self.client.get_matches(date=date)
            self._set_to_cache(cache_key, matches)
            return matches
        except Exception as e:
            logger.error(f"Error fetching matches for date {date}: {e}")
            return []
    
    def get_match_details(self, match_id):
        """
        Récupérer les détails d'un match spécifique
        
        Args:
            match_id: ID du match sur Sofascore
            
        Returns:
            Détails du match
        """
        cache_key = f"match_{match_id}"
        cached_data = self._get_from_cache(cache_key)
        if cached_data:
            return cached_data
            
        try:
            match_details = self.client.get_match_details(match_id)
            self._set_to_cache(cache_key, match_details)
            return match_details
        except Exception as e:
            logger.error(f"Error fetching match details for match_id {match_id}: {e}")
            return None
    
    def get_team_info(self, team_id):
        """
        Récupérer les informations d'une équipe
        
        Args:
            team_id: ID de l'équipe sur Sofascore
            
        Returns:
            Informations de l'équipe
        """
        cache_key = f"team_{team_id}"
        cached_data = self._get_from_cache(cache_key)
        if cached_data:
            return cached_data
            
        try:
            team_info = self.client.get_team_info(team_id)
            self._set_to_cache(cache_key, team_info)
            return team_info
        except Exception as e:
            logger.error(f"Error fetching team info for team_id {team_id}: {e}")
            return None
    
    def get_player_info(self, player_id):
        """
        Récupérer les informations d'un joueur
        
        Args:
            player_id: ID du joueur sur Sofascore
            
        Returns:
            Informations du joueur
        """
        cache_key = f"player_{player_id}"
        cached_data = self._get_from_cache(cache_key)
        if cached_data:
            return cached_data
            
        try:
            player_info = self.client.get_player_info(player_id)
            self._set_to_cache(cache_key, player_info)
            return player_info
        except Exception as e:
            logger.error(f"Error fetching player info for player_id {player_id}: {e}")
            return None
    
    def get_live_matches(self):
        """
        Récupérer les matches en direct
        
        Returns:
            Liste des matches en direct
        """
        cache_key = "live_matches"
        cached_data = self._get_from_cache(cache_key)
        if cached_data and time.time() - self._cache[cache_key][1] < 60:  # Cache de 60s pour les matches en direct
            return cached_data
            
        try:
            live_matches = self.client.get_live_matches()
            self._set_to_cache(cache_key, live_matches)
            return live_matches
        except Exception as e:
            logger.error(f"Error fetching live matches: {e}")
            return []
    
    def search_teams(self, query):
        """
        Rechercher des équipes
        
        Args:
            query: Terme de recherche
            
        Returns:
            Liste des équipes correspondantes
        """
        try:
            results = self.client.search_teams(query)
            return results
        except Exception as e:
            logger.error(f"Error searching teams with query '{query}': {e}")
            return []
    
    def search_players(self, query):
        """
        Rechercher des joueurs
        
        Args:
            query: Terme de recherche
            
        Returns:
            Liste des joueurs correspondants
        """
        try:
            results = self.client.search_players(query)
            return results
        except Exception as e:
            logger.error(f"Error searching players with query '{query}': {e}")
            return []
EOF

# Service de synchronisation des données
cat > app/services/data_sync.py << 'EOF'
import logging
from datetime import datetime
from app import db
from app.models.team import Team
from app.models.match import Match
from app.models.player import Player
from app.services.sofascore_service import SofascoreService

logger = logging.getLogger(__name__)

class DataSyncService:
    def __init__(self):
        self.sofascore = SofascoreService()
        
    def sync_team(self, sofascore_team_data):
        """
        Synchroniser une équipe depuis Sofascore
        
        Args:
            sofascore_team_data: Données de l'équipe depuis Sofascore
            
        Returns:
            Instance de Team
        """
        try:
            # Rechercher si l'équipe existe déjà
            team = Team.query.filter_by(sofascore_id=sofascore_team_data['id']).first()
            
            if not team:
                team = Team(sofascore_id=sofascore_team_data['id'])
                
            # Mettre à jour les données
            team.name = sofascore_team_data.get('name', team.name)
            team.short_name = sofascore_team_data.get('shortName', team.short_name)
            team.country = sofascore_team_data.get('country', {}).get('name', team.country)
            team.logo_url = sofascore_team_data.get('logo', {}).get('url', team.logo_url)
            team.founded = sofascore_team_data.get('founded', team.founded)
            team.stadium = sofascore_team_data.get('stadium', {}).get('name', team.stadium)
            team.stadium_capacity = sofascore_team_data.get('stadium', {}).get('capacity', team.stadium_capacity)
            
            db.session.add(team)
            db.session.commit()
            
            logger.info(f"Team synchronized: {team.name} (ID: {team.id})")
            return team
            
        except Exception as e:
            db.session.rollback()
            logger.error(f"Error syncing team {sofascore_team_data.get('name')}: {e}")
            raise
    
    def sync_match(self, sofascore_match_data):
        """
        Synchroniser un match depuis Sofascore
        
        Args:
            sofascore_match_data: Données du match depuis Sofascore
            
        Returns:
            Instance de Match
        """
        try:
            # Rechercher si le match existe déjà
            match = Match.query.filter_by(sofascore_id=sofascore_match_data['id']).first()
            
            if not match:
                match = Match(sofascore_id=sofascore_match_data['id'])
            
            # Synchroniser les équipes si nécessaire
            home_team_data = sofascore_match_data.get('homeTeam')
            away_team_data = sofascore_match_data.get('awayTeam')
            
            if home_team_data:
                home_team = self.sync_team(home_team_data)
                match.home_team_id = home_team.id
                
            if away_team_data:
                away_team = self.sync_team(away_team_data)
                match.away_team_id = away_team.id
            
            # Mettre à jour les informations du match
            match.competition = sofascore_match_data.get('tournament', {}).get('name', match.competition)
            match.round = sofascore_match_data.get('roundInfo', {}).get('name', match.round)
            match.status = sofascore_match_data.get('status', {}).get('type', match.status)
            
            # Gérer la date du match
            timestamp = sofascore_match_data.get('startTimestamp')
            if timestamp:
                match.match_date = datetime.fromtimestamp(timestamp)
            
            # Mettre à jour le score
            home_score = sofascore_match_data.get('homeScore', {})
            away_score = sofascore_match_data.get('awayScore', {})
            
            match.home_score = home_score.get('current', match.home_score)
            match.away_score = away_score.get('current', match.away_score)
            match.home_score_ht = home_score.get('period1', match.home_score_ht)
            match.away_score_ht = away_score.get('period1', match.away_score_ht)
            match.home_score_ft = home_score.get('normaltime', match.home_score_ft)
            match.away_score_ft = away_score.get('normaltime', match.away_score_ft)
            
            # Synchroniser les statistiques si disponibles
            stats = sofascore_match_data.get('statistics', {})
            if stats:
                for stat in stats:
                    stat_name = stat.get('name')
                    home_value = stat.get('home')
                    away_value = stat.get('away')
                    
                    if stat_name == 'Ball possession':
                        match.possession_home = home_value
                        match.possession_away = away_value
                    elif stat_name == 'Total shots':
                        match.shots_home = home_value
                        match.shots_away = away_value
                    elif stat_name == 'Shots on target':
                        match.shots_on_target_home = home_value
                        match.shots_on_target_away = away_value
                    elif stat_name == 'Corner kicks':
                        match.corners_home = home_value
                        match.corners_away = away_value
                    elif stat_name == 'Fouls':
                        match.fouls_home = home_value
                        match.fouls_away = away_value
                    elif stat_name == 'Yellow cards':
                        match.yellow_cards_home = home_value
                        match.yellow_cards_away = away_value
                    elif stat_name == 'Red cards':
                        match.red_cards_home = home_value
                        match.red_cards_away = away_value
            
            db.session.add(match)
            db.session.commit()
            
            logger.info(f"Match synchronized: {match.home_team_rel.name} vs {match.away_team_rel.name} (ID: {match.id})")
            return match
            
        except Exception as e:
            db.session.rollback()
            logger.error(f"Error syncing match {sofascore_match_data.get('id')}: {e}")
            raise
    
    def sync_player(self, sofascore_player_data, team_id):
        """
        Synchroniser un joueur depuis Sofascore
        
        Args:
            sofascore_player_data: Données du joueur depuis Sofascore
            team_id: ID de l'équipe du joueur
            
        Returns:
            Instance de Player
        """
        try:
            # Rechercher si le joueur existe déjà
            player = Player.query.filter_by(sofascore_id=sofascore_player_data['id']).first()
            
            if not player:
                player = Player(sofascore_id=sofascore_player_data['id'], team_id=team_id)
            
            # Mettre à jour les informations du joueur
            player.name = sofascore_player_data.get('name', player.name)
            player.full_name = sofascore_player_data.get('fullName', player.full_name)
            player.nationality = sofascore_player_data.get('country', {}).get('name', player.nationality)
            
            # Gérer la date de naissance
            birth_timestamp = sofascore_player_data.get('dateOfBirthTimestamp')
