//
//  GameScene.swift
//  Land It
//
//  Created by Ivan Setiawan on 27/05/25.
//

import SpriteKit
import CoreMotion

enum GameState {
    case menu
    case playing
    case gameOver
}

struct PhysicsCategory {
    static let fallingNode: UInt32 = 0x1 << 1
    static let platform: UInt32 = 0x1 << 2
}

class GameScene: SKScene, SKPhysicsContactDelegate {
    
    var motionManager = CMMotionManager()
    var score = 0 {
        didSet {
            if let gameGroup = childNode(withName: "gameGroup") {
                if let scoreLabel = gameGroup.childNode(withName: "scoreLabel") as? SKLabelNode {
                    scoreLabel.text = "\(score)"
                }
            }
            
        }
    }
    
    var menuGroup: SKNode!
    var gameGroup: SKNode!
    var gameOverGroup: SKNode!
    
    
    let fallingNodeName = "fallingNode"
    let platformNodeName = "platformNode"
    
    var currentState: GameState = .menu
    
    enum ShapeType: CaseIterable {
        case rectangle
        case square
        case circle
    }
        
    
    override func didMove(to view: SKView) {
        
        menuGroup = childNode(withName: "menuGroup")!
        gameGroup = childNode(withName: "gameGroup")!
        gameOverGroup = childNode(withName: "gameOverGroup")!
        
//        let backgroundMusic = SKAudioNode(fileNamed: "bg_music.mp3")
//        backgroundMusic.autoplayLooped = true
//        addChild(backgroundMusic)
        
        menuGroup.position = CGPoint(x: -size.width, y: 0)
        gameGroup.position = CGPoint(x: -size.width, y: 0)
        gameOverGroup.position = CGPoint(x: -size.width, y: 0)
        
        physicsWorld.contactDelegate = self
        motionManager.startAccelerometerUpdates()
        enterMenuState()
        
    }
    
    func didBegin(_ contact: SKPhysicsContact) {
        guard let nodeA = contact.bodyA.node, let nodeB = contact.bodyB.node else { return }
                
        // Determine which node is the platform
        let platformNode: SKNode?
            
        if nodeA.name == platformNodeName {
            platformNode = nodeA
        } else if nodeB.name == platformNodeName {
            platformNode = nodeB
        } else {
            platformNode = nil
        }
            
        // Remove the platform node with an animation
        if let platform = platformNode {
            if platform.userData == nil {
                platform.userData = NSMutableDictionary()
            }
            
            if platform.userData?["hasBeenHit"] as? Bool == true {
                // Platform has already been hit; ignore subsequent contacts
                return
            }
            
            // Mark the platform as hit
            platform.userData?["hasBeenHit"] = true
            
            score += 1
            let preloadSfx = SKAction.playSoundFileNamed("sfx_UI_Quirky7.mp3", waitForCompletion: false)
            run(preloadSfx)
            
            
            let wait = SKAction.wait(forDuration: 0.1)
            let disableCollision = SKAction.run {
                platform.physicsBody?.categoryBitMask = 0
                platform.physicsBody?.contactTestBitMask = 0
                platform.physicsBody?.collisionBitMask = 0
            }
            let scaleDown = SKAction.scale(to: 0.0, duration: 0.05)
            let remove = SKAction.removeFromParent()
            let sequence = SKAction.sequence([wait, disableCollision, scaleDown, remove])
            platform.run(sequence)
            
            if score % 2 == 0 {
                let preloadSfxRoundClear = SKAction.playSoundFileNamed("sfx_UI_Quirky18.mp3", waitForCompletion: false)
                run(preloadSfxRoundClear)
                spawnFallingNode()
                spawnPlatforms()
            }
                
        }
    }
    
    override func update(_ currentTime: TimeInterval) {
        // Called before each frame is rendered
        
        if let accelerometerData = motionManager.accelerometerData {
            // Clamp the x-axis acceleration to a range between -0.5 and 0.5
            let rawX = accelerometerData.acceleration.x
            let clampedX = max(min(rawX, 0.5), -0.5)
            
            physicsWorld.gravity = CGVector(dx: clampedX * 30, dy: -5)
        }

        
        // Check if falling node is out of bounds
        let offset = 20
        for node in children {
            if node.name == fallingNodeName {
                // Wrap-around horizontal
                if node.position.x < CGFloat(offset) {
                    node.position.x = size.width - CGFloat(offset)
                } else if node.position.x > size.width - CGFloat(offset) {
                    node.position.x = CGFloat(offset)
                }
                
                // If lose
                if node.position.y + node.frame.size.height < 0 {
                    // SFX
                    let preloadSfx = SKAction.playSoundFileNamed("sfx_UI_Quirky33.mp3", waitForCompletion: false)
                    run(preloadSfx)
                    enterGameOverState()
                }
            }
        }
    }
    
    func spawnFallingNode() {
        // Remove existing node
        clearFallingNode()
        
        if currentState != .playing { return }
        
        // Select random shape
        let shape = ShapeType.allCases.randomElement()!
        let node: SKNode
        
        switch shape {
        case .rectangle:
            let rectWidth = CGFloat.random(in: 80...120)
            let rectHeight = CGFloat.random(in: 80...120)
            let size = CGSize(width: rectWidth, height: rectHeight)
            let sprite = SKSpriteNode(color: .white, size: size)
            sprite.physicsBody = SKPhysicsBody(rectangleOf: size)
            node = sprite
        case .square:
            let squareLength = CGFloat.random(in: 80...120)
            let size = CGSize(width: squareLength, height: squareLength)
            let sprite = SKSpriteNode(color: .white, size: size)
            sprite.physicsBody = SKPhysicsBody(rectangleOf: size)
            node = sprite
        case .circle:
            let radius: CGFloat = CGFloat.random(in: 35...80)
            let shapeNode = SKShapeNode(circleOfRadius: radius)
            shapeNode.fillColor = .white
            shapeNode.strokeColor = .clear
            shapeNode.physicsBody = SKPhysicsBody(circleOfRadius: radius)
            node = shapeNode
        }
        
        // Common physics setup
        node.name = fallingNodeName
        
        if let body = node.physicsBody {
            body.affectedByGravity = true
            body.allowsRotation = true
            body.usesPreciseCollisionDetection = true
            body.restitution = 0.95
            body.linearDamping = 0.1
            body.mass = CGFloat.random(in: 0.8...1.1)
            body.categoryBitMask = 0
            body.contactTestBitMask = 0
            body.collisionBitMask = 0
        }
        
        // Position the node
        let padding: CGFloat = 120
        let minX = padding + node.frame.width / 2
        let maxX = size.width - padding - node.frame.width / 2
        let randomX = CGFloat.random(in: minX...maxX)
        
        let yOffset = CGFloat(150)
        let yPosition = yOffset + size.height + (node.frame.height / 2)
        
        node.position = CGPoint(x: randomX, y: yPosition)
        
        // Add rotation animation
        let rotationAngle = CGFloat.random(in: -CGFloat.pi/24...CGFloat.pi/24)
        let rotate = SKAction.rotate(byAngle: rotationAngle, duration: 0.05)
        
        // Enable collision
        let enableCollision = SKAction.run {
            node.physicsBody?.categoryBitMask = PhysicsCategory.fallingNode
            node.physicsBody?.contactTestBitMask = PhysicsCategory.platform
            node.physicsBody?.collisionBitMask = PhysicsCategory.platform
        }
        
        // Seq
        let sequence = SKAction.sequence([rotate, enableCollision])
        
        node.run(sequence)
        
        addChild(node)
    }
    
    func clearFallingNode() {
        // Remove existing node
        let scaleDown = SKAction.scale(to: 0.0, duration: 0.05)
        let remove = SKAction.removeFromParent()
        let sequence = SKAction.sequence([scaleDown, remove])
        
        // Disable collision
        childNode(withName: fallingNodeName)?.physicsBody?.categoryBitMask = 0
        childNode(withName: fallingNodeName)?.physicsBody?.contactTestBitMask = 0
        childNode(withName: fallingNodeName)?.physicsBody?.collisionBitMask = 0
        
        childNode(withName: fallingNodeName)?.run(sequence) // Run anim
    }
    
    func spawnPlatforms() {
        // Remove existing platforms
//        clearPlatforms()

        if currentState != .playing { return }
        
        let padding: CGFloat = 80

        for i in 0..<2 {
            let halfWidth = size.width / 2
            let platformSize = CGSize(width: CGFloat.random(in: 100...180), height: 40)
            let minX = CGFloat(i) * halfWidth + padding + platformSize.width / 2
            let maxX = CGFloat(i + 1) * halfWidth - padding - platformSize.width / 2
            let randomX = CGFloat.random(in: minX...maxX)
            
            let spacingY: CGFloat = 800
            let minY: CGFloat = padding + platformSize.height / 2
            let maxY: CGFloat = minY + spacingY - platformSize.height / 2 - padding
            let randomY = CGFloat.random(in:minY...maxY)
            let position = CGPoint(x: randomX, y: randomY)

            let platform = SKSpriteNode(color: .white, size: platformSize)
            platform.name = platformNodeName
            platform.position = position

            platform.physicsBody = SKPhysicsBody(rectangleOf: platformSize)
            platform.physicsBody?.isDynamic = false
            platform.physicsBody?.categoryBitMask = 0
            platform.physicsBody?.contactTestBitMask = 0
            platform.physicsBody?.collisionBitMask = 0
            
            // Add scale up
            platform.setScale(0)
            let scaleUp = SKAction.scale(to: 1, duration: 0.1)
            
            // Add rotation animation
            let rotationAngle = CGFloat.random(in: -CGFloat.pi/24...CGFloat.pi/24)
            let rotate = SKAction.rotate(byAngle: rotationAngle, duration: 0.1)
            
            // Wait so it doesn't get hit from previous round
            let wait = SKAction.wait(forDuration: 0.5)
            
            // Enable collision
            let enableCollision = SKAction.run {
                platform.physicsBody?.categoryBitMask = PhysicsCategory.platform
                platform.physicsBody?.contactTestBitMask = PhysicsCategory.fallingNode
                platform.physicsBody?.collisionBitMask = PhysicsCategory.fallingNode
            }
                
            // Run animations simultaneously after wait
            let group = SKAction.group([scaleUp, rotate])
            let sequence = SKAction.sequence([wait, group, enableCollision])
            
            platform.run(sequence)
            
            addChild(platform)
            
            
        }
    }
    
    func clearPlatforms() {
        // Remove existing platforms
        enumerateChildNodes(withName: platformNodeName) { node, _ in
            // Remove existing node
            // Enable collision
            let disableCollision = SKAction.run {
                node.physicsBody?.categoryBitMask = 0
                node.physicsBody?.contactTestBitMask = 0
                node.physicsBody?.collisionBitMask = 0
            }
            let scaleDown = SKAction.scale(to: 0.0, duration: 0.05)
            let remove = SKAction.removeFromParent()
            let sequence = SKAction.sequence([disableCollision, scaleDown, remove])
            node.run(sequence)
        }
    }
    
    func enterMenuState() {
        currentState = .menu
        
        // Show menu UI
        let moveIn = SKAction.move(to: CGPoint(x: 0, y: 0), duration: 0.2)
        let moveOut = SKAction.move(to: CGPoint(x: -size.width, y: 0), duration: 0.2)
        menuGroup.run(moveIn)
        gameGroup.run(moveOut)
        gameOverGroup.run(moveOut)
        
    }
    
    func enterPlayingState() {
        currentState = .playing
        
        // SFX
        let preloadSfx = SKAction.playSoundFileNamed("sfx_UI_Quirky7.mp3", waitForCompletion: false)
        run(preloadSfx)
        
        // Start game logic
        score = 0
        spawnPlatforms()
        spawnFallingNode()
        
        // Show UI
        let moveIn = SKAction.move(to: CGPoint(x: 0, y: 0), duration: 0.2)
        let moveOut = SKAction.move(to: CGPoint(x: -size.width, y: 0), duration: 0.2)
        menuGroup.run(moveOut)
        gameGroup.run(moveIn)
        gameOverGroup.run(moveOut)
    }
    
    func enterGameOverState() {
        currentState = .gameOver
        
        // Game over logic
        clearPlatforms()
        clearFallingNode()
        
        // Show game over UI
        
        let moveIn = SKAction.move(to: CGPoint(x: 0, y: 0), duration: 0.2)
        let moveOut = SKAction.move(to: CGPoint(x: -size.width, y: 0), duration: 0.2)
        menuGroup.run(moveOut)
        gameGroup.run(moveIn)
        gameOverGroup.run(moveIn)
        
    }
    
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        switch currentState {
        case .menu:
            // SFX
            let preloadSfx = SKAction.playSoundFileNamed("sfx_UI_Quirky1.mp3", waitForCompletion: false)
            run(preloadSfx)
            enterPlayingState()
        case .gameOver:
            // SFX
            let preloadSfx = SKAction.playSoundFileNamed("sfx_UI_Quirky22.mp3", waitForCompletion: false)
            run(preloadSfx)
            enterMenuState()
        default:
            break
        }
    }
}
